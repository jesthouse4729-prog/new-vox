import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';
import '../models/app_user.dart';
import '../models/room_state.dart';
import '../models/seat.dart';
import '../services/agora_service.dart';
import '../services/api_service.dart';
import '../services/socket_service.dart';

/// What kind of entry animation to play for the next frame.
class EntryEffect {
  const EntryEffect({required this.user, required this.effectId, required this.at});
  final AppUser user;
  final String effectId;
  final DateTime at;
}

/// Live voice-room state: seats, hands, moderation, voice activity, theme.
///
/// This is the Flutter half of Step 2 + Step 4.
class RoomProvider extends ChangeNotifier {
  RoomProvider({required this.roomId});

  final String roomId;
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;
  final AgoraService _agora = AgoraService.instance;

  RoomState? _state;
  String _myUserId = '';
  String? _myRole; // host | moderator | speaker | audience
  int? _mySeatIndex;
  bool _joined = false;
  bool _joining = true;
  String? _error;
  bool _selfMuted = false;
  String? _lastRtcToken;

  /// userId -> volume 0..100 (for the speaking ring)
  final Map<String, int> _voiceLevels = {};
  final Set<String> _speakingUsers = {};

  /// Recent join banners (avatar frame + entry effect), newest first.
  final List<EntryEffect> _entryEffects = [];

  /// Server notifications surfaced as snackbars/toasts.
  final List<Map<String, dynamic>> _notices = [];

  /// Set when the host kicked us out of the room.
  String? _kickReason;

  RoomState? get state => _state;
  String? get myRole => _myRole;
  int? get mySeatIndex => _mySeatIndex;
  bool get joined => _joined;
  bool get joining => _joining;
  String? get error => _error;
  bool get selfMuted => _selfMuted;
  String? get kickReason => _kickReason;
  List<EntryEffect> get entryEffects => List.unmodifiable(_entryEffects);
  List<Map<String, dynamic>> get notices => List.unmodifiable(_notices);

  AppUser? get me => _mySeatIndex != null ? _state?.seats[_mySeatIndex!].user : null;
  bool get iAmSeated => _mySeatIndex != null;
  bool get iAmHost => _myRole == 'host';
  bool get iCanModerate => _myRole == 'host' || _myRole == 'moderator';
  bool get handRaisedByMe => _state?.handQueue.any((u) => u.id == _myUserId) ?? false;
  int get audienceCount => _state?.audienceCount ?? 0;
  int get seatedCount => _state?.occupiedSeats ?? 0;
  List<Seat> get seats => _state?.seats ?? const [];

  /// The signed-in user's id (set on join).
  String get myUserId => _myUserId;
  bool get isMe => _myUserId.isNotEmpty;

  int voiceLevelOf(String userId) => _voiceLevels[userId] ?? 0;
  bool isSpeaking(String userId) => _speakingUsers.contains(userId);

  /// ------------------------------------------------------------------
  /// JOIN / LEAVE
  /// ------------------------------------------------------------------
  /// [myUserId] is the signed-in user's id — needed to know which seat is ours.
  Future<bool> join({required String myUserId, bool publish = false}) async {
    _myUserId = myUserId;
    _joining = true;
    _error = null;
    notifyListeners();

    _bindSocketEvents();

    try {
      final ack = await _socket.joinRoom(roomId);
      if (ack is! Map || ack['ok'] != true) {
        _error = (ack is Map ? (ack['message'] ?? ack['error']) : 'Failed to join room').toString();
        _joining = false;
        notifyListeners();
        return false;
      }

      _state = RoomState.fromJson(_asMap(ack['room']));
      _myRole = ack['role'] as String?;
      _mySeatIndex = (ack['seatIndex'] as num?)?.toInt();
      _selfMuted = ack['isMuted'] as bool? ?? false;

      final rtc = _asMap(ack['rtc']);
      _lastRtcToken = rtc['token'] as String?;

      // Agora uids must be ints — the server echoes ours back when it can.
      final rawUid = rtc['uid']?.toString();
      final uid = (rawUid != null ? int.tryParse(rawUid) : null) ?? _stableUid(myUserId);
      final seated = _mySeatIndex != null || publish;

      await _agora.join(
        channel: _state!.agoraChannel,
        token: _lastRtcToken,
        uid: uid,
        publish: seated,
      );

      _joined = true;
      _joining = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _joining = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> leave() async {
    _socket.leaveRoom();
    await _agora.leave();
    _unbindSocketEvents();
    _joined = false;
    _state = null;
  }

  /// Agora uids are ints; derive a stable positive 31-bit hash from the id.
  int _stableUid(String value) {
    if (value.isEmpty) return 1;
    final numeric = int.tryParse(value);
    if (numeric != null) return numeric & 0x7fffffff;
    var hash = 0;
    for (final c in value.codeUnits) {
      hash = (hash * 31 + c) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  /// ------------------------------------------------------------------
  /// SOCKET EVENTS (server -> client)
  /// ------------------------------------------------------------------
  void _bindSocketEvents() {
    _socket.on('room:state', _onRoomState);
    _socket.on('seat:updated', _onSeatUpdated);
    _socket.on('hand:queue', _onHandQueue);
    _socket.on('user:joined', _onUserJoined);
    _socket.on('user:left', (_) => notifyListeners());
    _socket.on('user:muted', _onUserMuted);
    _socket.on('user:kicked', (d) => _pushNotice({'kind': 'user_kicked', ..._asMap(d)}));
    _socket.on('room:kicked', _onKicked);
    _socket.on('voice:speaking', _onSpeaking);
    _socket.on('user:entry_effect', _onEntryEffect);
    _socket.on('room:theme', _onTheme);
    _socket.on('app:notification', _onNotice);
    _socket.on('app:error', (d) => _pushNotice({'kind': 'error', ..._asMap(d)}));

    _agora.addSpeakingListener((userId, speaking, level) {
      _voiceLevels[userId] = level;
      if (speaking) {
        _speakingUsers.add(userId);
      } else {
        _speakingUsers.remove(userId);
      }
      notifyListeners();
    });
    _agora.addConnectionListener((reason) => _pushNotice({'kind': 'voice_reconnected', 'reason': reason}));
  }

  void _unbindSocketEvents() {
    for (final e in [
      'room:state',
      'seat:updated',
      'hand:queue',
      'user:joined',
      'user:left',
      'user:muted',
      'user:kicked',
      'room:kicked',
      'voice:speaking',
      'user:entry_effect',
      'room:theme',
      'app:notification',
      'app:error',
    ]) {
      _socket.off(e);
    }
    _agora.removeSpeakingListeners();
  }

  void _onRoomState(dynamic data) {
    final map = _asMap(data);
    if (map.isEmpty) return;
    _state = RoomState.fromJson(map);
    _mySeatIndex = _state!.seatOf(_myUserId)?.index;
    _myRole = _deriveRole(_state!);
    notifyListeners();
  }

  String? _deriveRole(RoomState s) {
    final mine = s.seatOf(_myUserId);
    if (mine == null) {
      return s.isModerator(_myUserId) ? 'moderator' : 'audience';
    }
    if (mine.isHost) return 'host';
    if (s.moderatorIds.contains(_myUserId)) return 'moderator';
    if (!mine.isEmpty) return 'speaker';
    return 'audience';
  }

  void _onSeatUpdated(dynamic data) {
    final map = _asMap(data);
    final type = map['type'] as String?;

    if (type == 'seated') {
      // We were invited/approved onto a seat.
      _mySeatIndex = (map['seatIndex'] as num?)?.toInt();
      _myRole = 'speaker';
      _selfMuted = map['isMuted'] as bool? ?? false;
      final seatedRtc = _asMap(map['rtc']);
      _lastRtcToken = seatedRtc['token'] as String?;
      _agora.becomePublisher(token: _lastRtcToken);
      _agora.setMuted(_selfMuted);
      _pushNotice({'kind': 'seated', 'seatIndex': _mySeatIndex, 'invited': map['invited'] == true});
    } else if (type == 'unseated') {
      _mySeatIndex = null;
      _myRole = 'audience';
      final seatedRtc = _asMap(map['rtc']);
      _lastRtcToken = seatedRtc['token'] as String?;
      _agora.becomeAudience(token: _lastRtcToken);
      _pushNotice({'kind': 'unseated', 'reason': map['reason']});
    } else if (type == 'public') {
      final seat = map['seat'];
      if (seat is Map<String, dynamic>) {
        _applySeat(seat);
      } else if (map['action'] == 'leave_seat' && map['seatIndex'] != null) {
        final idx = (map['seatIndex'] as num).toInt();
        if (_state != null && idx < _state!.seats.length) {
          final updated = [..._state!.seats];
          updated[idx] = updated[idx].copyWith(clearUser: true, clearUserObject: true);
          _state = _copyWith(seats: updated);
        }
        // Only clear *our* seat tracking, not someone else's departure.
        if (map['userId'] == _myUserId) {
          _mySeatIndex = null;
          _myRole = 'audience';
        }
      }
      if (map['userId'] != null && map['userId'] == _myUserId && map['action'] == 'join_seat') {
        _mySeatIndex = (map['seat']?['index'] as num?)?.toInt() ?? _mySeatIndex;
        _myRole = 'speaker';
      }
    }
    notifyListeners();
  }

  void _applySeat(Map<String, dynamic> seatJson) {
    final incoming = Seat.fromJson(seatJson);
    if (_state == null || incoming.index >= _state!.seats.length) return;
    final updated = [..._state!.seats];
    updated[incoming.index] = incoming;
    _state = _copyWith(seats: updated);
  }

  RoomState _copyWith({List<Seat>? seats, List<AppUser>? handQueue, int? audienceCount, RoomTheme? theme}) {
    final s = _state!;
    return RoomState(
      id: s.id,
      title: s.title,
      description: s.description,
      topic: s.topic,
      coverUrl: s.coverUrl,
      tags: s.tags,
      privacy: s.privacy,
      ownerId: s.ownerId,
      moderatorIds: s.moderatorIds,
      agoraChannel: s.agoraChannel,
      maxSeats: s.maxSeats,
      audienceCount: audienceCount ?? s.audienceCount,
      seats: seats ?? s.seats,
      handQueue: handQueue ?? s.handQueue,
      theme: theme ?? s.theme,
      isLive: s.isLive,
      totalGiftsReceived: s.totalGiftsReceived,
      peakAudience: s.peakAudience,
    );
  }

  void _onHandQueue(dynamic data) {
    final map = _asMap(data);
    final queue = (map['queue'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    _state = _state == null ? null : _copyWith(handQueue: queue);
    notifyListeners();
  }

  void _onUserJoined(dynamic data) {
    final map = _asMap(data);
    final raw = map['user'];
    if (raw is Map) {
      _entryEffects.insert(0, EntryEffect(
        user: AppUser.fromJson(Map<String, dynamic>.from(raw)),
        effectId: (map['entryEffectId'] as String?) ?? 'effect_none',
        at: DateTime.now(),
      ));
      if (_entryEffects.length > 6) _entryEffects.removeLast();
    }
    notifyListeners();
  }

  void _onEntryEffect(dynamic data) {
    final map = _asMap(data);
    final raw = map['user'];
    if (raw is Map) {
      _entryEffects.insert(0, EntryEffect(
        user: AppUser.fromJson(Map<String, dynamic>.from(raw)),
        effectId: (map['effectId'] as String?) ?? 'effect_none',
        at: DateTime.now(),
      ));
      if (_entryEffects.length > 6) _entryEffects.removeLast();
    }
    notifyListeners();
  }

  void _onUserMuted(dynamic data) {
    final map = _asMap(data);
    final target = map['userId'] as String?;

    if (map['muted'] != null && target == _myUserId) {
      _selfMuted = map['muted'] as bool;
      _agora.setMuted(_selfMuted);
      _pushNotice({'kind': 'muted_by_host', 'muted': _selfMuted});
    }

    // Remote mute: silence rendering of that uid.
    if (target != null && map['muted'] == true) {
      _agora.muteRemote(target, true);
    }

    if (map['seatIndex'] != null && _state != null) {
      final idx = (map['seatIndex'] as num).toInt();
      final updated = [..._state!.seats];
      if (idx < updated.length) {
        updated[idx] = updated[idx].copyWith(isMuted: map['muted'] as bool? ?? false);
        _state = _copyWith(seats: updated);
      }
    }
    notifyListeners();
  }

  void _onKicked(dynamic data) {
    final map = _asMap(data);
    _kickReason = (map['reason'] as String?) ?? 'You were removed from the room';
    _agora.leave();
    _joined = false;
    notifyListeners();
  }

  void _onSpeaking(dynamic data) {
    final map = _asMap(data);
    final userId = map['userId'] as String?;
    if (userId == null) return;
    final speaking = map['speaking'] as bool? ?? false;
    final level = (map['level'] as num?)?.toInt() ?? 0;
    _voiceLevels[userId] = level;
    if (speaking) {
      _speakingUsers.add(userId);
    } else {
      _speakingUsers.remove(userId);
    }
    notifyListeners();
  }

  void _onTheme(dynamic data) {
    final map = _asMap(data);
    if (_state == null) return;
    final themeJson = map['theme'] is Map ? _asMap(map['theme']) : map;
    if (themeJson.isEmpty) return;
    _state = _copyWith(theme: RoomTheme.fromJson(themeJson));
    notifyListeners();
  }

  void _onNotice(dynamic data) {
    _pushNotice(_asMap(data));
    notifyListeners();
  }

  void _pushNotice(Map<String, dynamic> n) {
    _notices.insert(0, {'...at': DateTime.now().toIso8601String(), ...n});
    if (_notices.length > 30) _notices.removeLast();
  }

  Map<String, dynamic> _asMap(dynamic d) => d is Map<String, dynamic> ? d : (d is Map ? Map<String, dynamic>.from(d) : const {});

  /// Called by the UI once a notice has been shown.
  void clearNotice(int index) {
    if (index < _notices.length) {
      _notices.removeAt(index);
      notifyListeners();
    }
  }

  void clearKick() {
    _kickReason = null;
    notifyListeners();
  }

  /// ------------------------------------------------------------------
  /// ACTIONS (client -> server)
  /// ------------------------------------------------------------------
  Future<void> raiseHand() async {
    final ack = await _socket.raiseHand();
    if (ack is Map && ack['error'] != null) _pushNotice({'kind': 'error', 'message': ack['message'] ?? ack['error']});
    notifyListeners();
  }

  Future<void> lowerHand() => _socket.lowerHand().then((_) => notifyListeners());

  Future<void> approveHand({String? userId}) async {
    await _socket.approveHand(userId: userId);
    notifyListeners();
  }

  Future<void> declineHand({String? userId}) => _socket.declineHand(userId: userId);

  Future<void> inviteToSeat(String userId, {int? seatIndex}) => _socket.inviteSeat(userId: userId, seatIndex: seatIndex);

  Future<void> leaveSeat() => _socket.leaveSeat();

  Future<void> moveToSeat(String userId, int toIndex) => _socket.moveSeat(userId: userId, toIndex: toIndex);

  Future<void> toggleMuteFor(Seat seat) async {
    if (seat.isEmpty) return;
    await _socket.moderate(
      action: seat.isMuted ? 'unmute' : 'mute',
      userId: seat.userId,
    );
  }

  Future<void> kickUser(String userId, {String? banReason}) =>
      _socket.moderate(action: 'kick', userId: userId, reason: banReason);

  Future<void> removeFromSeat(String userId) => _socket.moderate(action: 'remove_seat', userId: userId);

  Future<void> makeModerator(String userId) => _socket.moderate(action: 'make_moderator', userId: userId);

  Future<void> removeModerator(String userId) => _socket.moderate(action: 'remove_moderator', userId: userId);

  Future<void> toggleSelfMute() async {
    _selfMuted = !_selfMuted;
    await _agora.setMuted(_selfMuted);
    // Reflect locally even before the server echoes back.
    if (_mySeatIndex != null && _state != null) {
      final updated = [..._state!.seats];
      updated[_mySeatIndex!] = updated[_mySeatIndex!].copyWith(isMuted: _selfMuted);
      _state = _copyWith(seats: updated);
    }
    notifyListeners();
  }

  /// Everyone currently listening but not seated (host invite flow).
  Future<List<AppUser>> fetchAudience() async {
    try {
      final ack = await _socket.emitWithAck('room:audience');
      if (ack is Map && ack['ok'] == true) {
        return (ack['audience'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
            .where((u) => u.id.isNotEmpty && u.id != _myUserId)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  /// Tell the server whether we're actively speaking (drives everyone's ring).
  void reportSpeaking(bool speaking, {int level = 0}) {
    _socket.syncPresence(speaking: speaking, level: level);
  }

  /// Host edits theme/title (Step 4).
  Future<void> updateTheme(Map<String, dynamic> theme) async {
    try {
      await _api.updateRoom(roomId, {'theme': theme});
    } on ApiException catch (e) {
      _pushNotice({'kind': 'error', 'message': e.message});
      notifyListeners();
    }
  }

  Future<void> updateRoomInfo({String? title, String? description, String? topic}) async {
    try {
      await _api.updateRoom(roomId, {
        if (title != null) 'title': title,
        if (description != null) 'description': description,
        if (topic != null) 'topic': topic,
      });
    } catch (_) {}
  }

  /// Convenience for the UI: seat count vs. configured maximum.
  int get maxSeats => _state?.maxSeats ?? AppConfig.speakerSeatCount;
}
