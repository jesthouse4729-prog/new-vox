import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';

/// Agora RTC wrapper (Step 2).
///
/// Responsibilities:
///  * join/leave the room channel with the token minted by our backend
///  * publish mic audio only when seated (audience = subscribe only)
///  * honour server-driven mute/kick
///  * expose volume levels so seat avatars can show a speaking ring
///
/// To use LiveKit instead, reimplement this class's public API against
/// `livekit_client` — the rest of the app is transport-agnostic.
class AgoraService {
  AgoraService._();
  static final AgoraService instance = AgoraService._();

  /// Local mic toggle — the *actual* voice activity for our own uid, used to
  /// drive the speaking ring others see on our avatar.
  double _localLevel = 0;
  bool _localSpeaking = false;

  bool get isLocallySpeaking => _localSpeaking;
  int get localLevel => _localLevel.round();

  RtcEngine? _engine;
  String? _currentChannel;
  int _myUid = 0;
  bool _joined = false;
  bool _muted = false;

  /// userId -> latest volume 0..100
  final Map<String, int> _levels = {};
  final Set<String> _speaking = {};

  final List<void Function(String userId, bool speaking, int level)> _onSpeaking = [];
  final List<void Function(int reason)> _onConnectionLost = [];
  final List<void Function(bool speaking, int level)> _onLocalSpeaking = [];

  bool get isJoined => _joined;
  bool get isMuted => _muted;
  String? get currentChannel => _currentChannel;

  int levelOf(String userId) => _levels[userId] ?? 0;
  bool isSpeaking(String userId) => _speaking.contains(userId);

  void addSpeakingListener(void Function(String userId, bool speaking, int level) cb) => _onSpeaking.add(cb);
  void addLocalSpeakingListener(void Function(bool speaking, int level) cb) => _onLocalSpeaking.add(cb);
  void removeSpeakingListeners() {
    _onSpeaking.clear();
    _onLocalSpeaking.clear();
  }

  void _notifyLocalSpeaking() {
    for (final cb in _onLocalSpeaking) cb(_localSpeaking, _localLevel.round());
  }

  void addConnectionListener(void Function(int reason) cb) => _onConnectionLost.add(cb);

  Future<void> _ensureEngine() async {
    if (_engine != null) return;

    final engine = createAgoraRtcEngine();
    await engine.initialize(RtcEngineContext(
      appId: AppConfig.agoraAppId,
      channelProfile: ChannelProfileType.channelProfileCommunication,
    ));

    await engine.enableAudio();
    await engine.setAudioProfile(
      profile: AudioProfileType.audioProfileMusicHighQuality,
      scenario: AudioScenarioType.audioScenarioChatroom,
    );

    // Volume indicator for the speaking-ring effect (Step 4).
    await engine.enableAudioVolumeIndication(
      interval: 200,
      smooth: 3,
      reportVad: true,
    );

    engine.registerEventHandler(
      RtcEngineEventHandler(
        onUserJoined: (conn, uid, elapsed) {},
        onUserOffline: (conn, uid, reason) {
          _levels.remove('$uid');
          _speaking.remove('$uid');
          for (final cb in _onSpeaking) cb('$uid', false, 0);
        },
        onAudioVolumeIndication: (conn, speakers, speakerNumber, totalVolume) {
          for (final s in speakers) {
            final uid = '${s.uid}';
            final level = ((s.volume ?? 0) * 100 ~/ 127).clamp(0, 100);

            // Our own volume: feed it back so the room can broadcast it.
            if (uid == '$_myUid') {
              _localLevel = level.toDouble();
              final was = _localSpeaking;
              _localSpeaking = !_muted && level > 5;
              if (was != _localSpeaking) _notifyLocalSpeaking();
              continue;
            }

            final wasSpeaking = _speaking.contains(uid);
            final nowSpeaking = level > 5;
            _levels[uid] = level;
            if (nowSpeaking) {
              _speaking.add(uid);
            } else {
              _speaking.remove(uid);
            }
            if (wasSpeaking != nowSpeaking || nowSpeaking) {
              for (final cb in _onSpeaking) cb(uid, nowSpeaking, level);
            }
          }
        },
        onConnectionStateChanged: (conn, state, reason) {
          if (state == ConnectionStateType.connectionStateDisconnected) {
            for (final cb in _onConnectionLost) cb(reason.index);
          }
        },
        onTokenPrivilegeWillExpire: (conn, token) async {
          // Real apps refresh the token through the API here.
        },
      ),
    );

    await engine.enableAudio();
    _engine = engine;
  }

  /// Join [channel] as [uid]. [publish] = seated speaker.
  Future<void> join({
    required String channel,
    required String? token,
    required int uid,
    required bool publish,
  }) async {
    await _ensureEngine();
    final engine = _engine!;

    if (_joined && _currentChannel == channel) return;

    _myUid = uid;
    _currentChannel = channel;

    if (publish) {
      await engine.startPreview();
      await engine.muteLocalAudioStream(false);
      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    } else {
      // Audience: listen only.
      await engine.setClientRole(role: ClientRoleType.clientRoleAudience);
      await engine.muteLocalAudioStream(true);
    }

    await engine.joinChannel(
      token: token ?? '',
      channelId: channel,
      uid: uid,
      options: ChannelMediaOptions(
        autoSubscribeAudio: true,
        autoSubscribeVideo: false,
        publishMicrophoneTrack: publish,
        clientRoleType: publish
            ? ClientRoleType.clientRoleBroadcaster
            : ClientRoleType.clientRoleAudience,
      ),
    );
    _joined = true;
  }

  /// Leave the current channel (used on screen dispose / kick).
  Future<void> leave() async {
    final engine = _engine;
    if (engine != null && _joined) {
      await engine.leaveChannel();
    }
    _joined = false;
    _currentChannel = null;
    _levels.clear();
    _speaking.clear();
    if (_localSpeaking) {
      _localSpeaking = false;
      _localLevel = 0;
      _notifyLocalSpeaking();
    }
    _localLevel = 0;
  }

  /// Promote an audience member to a broadcaster after being seated.
  Future<void> becomePublisher({required String? token}) async {
    final engine = _engine;
    if (engine == null) return;
    await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    await engine.muteLocalAudioStream(false);
    _muted = false;
    if (token != null && token.isNotEmpty && _currentChannel != null) {
      await engine.renewToken(token);
    }
  }

  /// Demote back to audience after standing up.
  Future<void> becomeAudience({required String? token}) async {
    final engine = _engine;
    if (engine == null) return;
    await engine.muteLocalAudioStream(true);
    await engine.setClientRole(role: ClientRoleType.clientRoleAudience);
    _muted = true;
    if (token != null && token.isNotEmpty && _currentChannel != null) {
      await engine.renewToken(token);
    }
  }

  /// Local mic toggle (self-mute).
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    await _engine?.muteLocalAudioStream(muted);
  }

  /// Remote mute forced by the host: silence the *rendering* of that user.
  Future<void> muteRemote(String uid, bool muted) async {
    final parsed = int.tryParse(uid);
    if (parsed == null) return;
    await _engine?.muteRemoteAudioStream(uid: parsed, mute: muted);
  }

  Future<void> dispose() async {
    await leave();
    await _engine?.release();
    _engine = null;
  }
}
