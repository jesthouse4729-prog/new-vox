import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../models/seat.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/gift_provider.dart';
import '../../providers/room_provider.dart';
import '../../services/agora_service.dart';
import '../../services/api_service.dart';
import '../../widgets/gift_animation_overlay.dart';
import '../../widgets/room_background.dart';
import '../../widgets/speaker_avatar.dart';
import 'widgets/chat_sheet.dart';
import 'widgets/gift_panel.dart';
import 'widgets/hand_queue_panel.dart';
import 'widgets/moderation_sheet.dart';
import 'widgets/seat_grid.dart';
import 'widgets/theme_sheet.dart';

/// The live voice room: seats, moderation, gifts, chat, theme, voice rings.
class VoiceRoomScreen extends StatefulWidget {
  const VoiceRoomScreen({super.key, required this.roomId, this.initialTitle});

  final String roomId;
  final String? initialTitle;

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> with TickerProviderStateMixin {
  late final RoomProvider _room;
  late final ChatProvider _chat;
  late final GiftProvider _gifts;

  Timer? _typingPrune;
  Timer? _speakingTicker;
  bool _left = false;

  @override
  void initState() {
    super.initState();

    final auth = context.read<AuthProvider>();
    _room = RoomProvider(roomId: widget.roomId);
    _chat = ChatProvider(roomId: widget.roomId, myUserId: auth.user.id);
    _gifts = GiftProvider(roomId: widget.roomId);

    _gifts.attach();

    WidgetsBinding.instance.addPostFrameCallback((_) => _join());
  }

  Future<void> _join() async {
    final auth = context.read<AuthProvider>();
    final ok = await _room.join(myUserId: auth.user.id);
    if (!mounted) return;
    if (!ok) {
      Ui.snack(context, _room.error ?? 'Could not join room', error: true);
      Navigator.pop(context, false);
      return;
    }
    setState(() {});
    _startTimers();
  }

  void _startTimers() {
    _typingPrune?.cancel();
    _typingPrune = Timer.periodic(const Duration(seconds: 2), (_) => _chat.pruneTyping());

    // Local mic activity -> relay our real speaking flag every 300ms so every
    // other client can draw the ring on our avatar.
    _speakingTicker?.cancel();
    _speakingTicker = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (!mounted || !_room.joined) return;
      final agora = AgoraService.instance;
      final active = !_room.selfMuted && agora.isLocallySpeaking;
      _room.reportSpeaking(active, level: active ? agora.localLevel : 0);
    });
  }

  @override
  void dispose() {
    _typingPrune?.cancel();
    _speakingTicker?.cancel();
    if (!_left) {
      _room.leave();
      _chat.detach();
      _gifts.detach();
    }
    super.dispose();
  }

  Future<void> _leave() async {
    _left = true;
    await _room.leave();
    _chat.detach();
    _gifts.detach();
    if (mounted) Navigator.pop(context, true);
  }

  // ---- moderation adapter -------------------------------------------------
  late final _moderation = _Adapter(this);

  void _showModeration(Seat seat) {
    if (!_room.iCanModerate || seat.isEmpty) return;
    ModerationSheet.show(
      context,
      seat: seat,
      controller: _moderation,
      isOwner: _room.iAmHost,
    );
  }

  // ---- UI helpers --------------------------------------------------------
  /// Host/moderator taps an empty seat -> pick an audience member to invite.
  Future<void> _showInviteSheet(int seatIndex) async {
    if (!_room.iCanModerate) return;

    final audience = await _room.fetchAudience();
    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text(
                  'Invite to seat ${seatIndex + 1}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: audience.isEmpty
                    ? const Center(
                        child: Text(
                          'No audience members available right now',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: audience.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                        itemBuilder: (context, i) {
                          final u = audience[i];
                          return ListTile(
                            leading: SpeakerAvatar(user: u, size: 40),
                            title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('@${u.username} · LV.${u.level}',
                                style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary)),
                            trailing: const Icon(Icons.person_add_alt_1, color: AppTheme.accent, size: 20),
                            onTap: () {
                              Navigator.pop(ctx);
                              _room.inviteToSeat(u.id, seatIndex: seatIndex);
                              Ui.toast(context, 'Invited ${u.displayName} to speak');
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGifts() {
    final hostSeat = _room.seats.isNotEmpty ? _room.seats.first : null;
    Ui.sheet(
      context,
      GiftPanel(
        receiverId: hostSeat?.userId,
        receiverName: hostSeat?.user?.displayName ?? 'the host',
      ),
    );
  }

  void _showChat() {
    Ui.sheet(
      context,
      ChatSheet(
        roomId: widget.roomId,
        myUserId: context.read<AuthProvider>().user.id,
        onModerateDelete: _room.iCanModerate ? (id) => _chat.deleteMessage(id) : null,
      ),
    );
  }

  void _showProfileSheet(Seat seat) {
    if (seat.isEmpty) return;
    final user = seat.user;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpeakerAvatar(user: user, size: 78, speaking: seat.userId != null && _room.isSpeaking(seat.userId!)),
            const SizedBox(height: 12),
            Text(user?.displayName ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('@${user?.username ?? ''} · LV.${user?.level ?? 1}',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _miniStat('💎', '${user?.diamonds ?? 0}'),
                const SizedBox(width: 12),
                _miniStat('⭐', '${user?.points ?? 0}'),
                const SizedBox(width: 12),
                _miniStat('🎙️', '${_room.state?.seats.where((s) => s.userId != null).length ?? 0}'),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _showGifts();
                    },
                    icon: const Icon(Icons.card_giftcard_rounded),
                    label: const Text('Send gift'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.gold,
                      side: BorderSide(color: AppTheme.gold.withValues(alpha: 0.5)),
                    ),
                  ),
                ),
                if (_room.iCanModerate) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showModeration(seat);
                      },
                      icon: const Icon(Icons.tune),
                      label: const Text('Moderate'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.5)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String emoji, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: AppTheme.surfaceLight, borderRadius: BorderRadius.circular(14)),
        child: Text('$emoji $value', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      );

  // ---- build -------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return ChangeNotifierProvider.value(
      value: _room,
      child: Consumer<RoomProvider>(
        builder: (context, room, _) {
          if (room.joining) {
            return Scaffold(
              body: Container(
                decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.accent),
                ),
              ),
            );
          }

          final kicked = room.kickReason;
          if (kicked != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _showKickedDialog(kicked));
          }

          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _leave();
            },
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  RoomBackground(theme: room.state?.theme),

                  SafeArea(
                    child: Column(
                      children: [
                        _topBar(room),
                        const SizedBox(height: 6),
                        _metaRow(room),
                        const SizedBox(height: 10),
                        // Raise-hand / moderation queue
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: HandQueuePanel(
                            queue: room.state?.handQueue ?? const [],
                            isHost: room.iAmHost,
                            myUserId: auth.user.id,
                            onMyToggle: () => room.handRaisedByMe ? room.lowerHand() : room.raiseHand(),
                            onApprove: (u) => room.approveHand(userId: u.id),
                            onDecline: (u) => room.declineHand(userId: u.id),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Seats
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: SeatGrid(
                              seats: room.seats,
                              myUserId: auth.user.id,
                              canModerate: room.iCanModerate,
                              voiceLevelOf: room.voiceLevelOf,
                              isSpeaking: room.isSpeaking,
                              onSeatTap: (s) => _showProfileSheet(s),
                              onSeatLongPress: (s) => _showModeration(s),
                              onEmptySeatTap: _showInviteSheet,
                            ),
                          ),
                        ),

                        _bottomBar(room),
                      ],
                    ),
                  ),

                  // Gift animations (Step 3)
                  GiftAnimationOverlay(
                    queue: _gifts.queue,
                    onComplete: _gifts.removeAnimation,
                  ),

                  // Entry-effect banners (Step 4)
                  _EntryEffectBanner(room: room),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _topBar(RoomProvider room) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: _leave,
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), shape: BoxShape.circle),
              child: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  room.state?.title ?? widget.initialTitle ?? 'Room',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                Text(
                  room.state?.topic ?? '',
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          if (room.iAmHost)
            IconButton(
              tooltip: 'Room theme',
              onPressed: () => Ui.sheet(context, ThemeSheet(room: room)),
              icon: const Icon(Icons.palette_outlined),
            ),
          IconButton(
            tooltip: 'Room options',
            onPressed: () => _showRoomOptions(room),
            icon: const Icon(Icons.more_horiz_rounded),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(RoomProvider room) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _metaChip(Icons.headset_rounded, '${room.audienceCount} listening'),
        const SizedBox(width: 10),
        _metaChip(Icons.mic_rounded, '${room.seatedCount}/${room.maxSeats} seats'),
        if (room.state?.totalGiftsReceived != null && room.state!.totalGiftsReceived > 0) ...[
          const SizedBox(width: 10),
          _metaChip(Icons.card_giftcard_rounded, '🪙 ${Ui.formatCoins(room.state!.totalGiftsReceived)}'),
        ],
      ],
    );
  }

  Widget _metaChip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.30),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppTheme.textSecondary),
            const SizedBox(width: 5),
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary)),
          ],
        ),
      );

  Widget _bottomBar(RoomProvider room) {
    final seated = room.iAmSeated;
    final handRaised = room.handRaisedByMe;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          // Mic / raise hand (context dependent)
          if (seated)
            _circleBtn(
              icon: room.selfMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
              color: room.selfMuted ? AppTheme.danger : AppTheme.accent,
              onTap: () => room.toggleSelfMute(),
            )
          else
            _circleBtn(
              icon: handRaised ? Icons.back_hand_rounded : Icons.pan_tool_alt_rounded,
              color: handRaised ? AppTheme.gold : AppTheme.textSecondary,
              filled: handRaised,
              onTap: () => handRaised ? room.lowerHand() : room.raiseHand(),
            ),

          if (seated && !room.iAmHost) ...[
            const SizedBox(width: 8),
            _circleBtn(
              icon: Icons.airline_seat_recline_normal_outlined,
              color: AppTheme.textSecondary,
              onTap: () => room.leaveSeat(),
            ),
          ],
          if (room.iAmSeated && room.iAmHost) ...[
            const SizedBox(width: 8),
            _circleBtn(
              icon: Icons.palette_outlined,
              color: AppTheme.gold,
              onTap: () => Ui.sheet(context, ThemeSheet(room: room)),
            ),
          ],

          const SizedBox(width: 8),
          Expanded(child: _actionButton(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'Chat',
            onTap: _showChat,
          )),
          const SizedBox(width: 8),
          Expanded(child: _actionButton(
            icon: Icons.card_giftcard_rounded,
            label: 'Gift',
            color: AppTheme.gold,
            onTap: _showGifts,
            highlight: true,
          )),
        ],
      ),
    );
  }

  Widget _circleBtn({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return Material(
      color: filled ? color : color.withValues(alpha: 0.16),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Icon(icon, color: filled ? Colors.white : color, size: 24),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = AppTheme.accent,
    bool highlight = false,
  }) {
    return Material(
      color: highlight ? color : color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: highlight ? Colors.black : color),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: highlight ? Colors.black : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRoomOptions(RoomProvider room) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Room info'),
              subtitle: Text(room.state?.description ?? '—', maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(context),
            ),
            if (room.iCanModerate)
              ListTile(
                leading: const Icon(Icons.palette_outlined, color: AppTheme.gold),
                title: const Text('Change room theme'),
                onTap: () {
                  Navigator.pop(context);
                  Ui.sheet(context, ThemeSheet(room: room));
                },
              ),
            if (room.iAmHost)
              ListTile(
                leading: const Icon(Icons.stop_circle_outlined, color: AppTheme.danger),
                title: const Text('End room for everyone'),
                onTap: () async {
                  Navigator.pop(context);
                  await _endRoom(room);
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _endRoom(RoomProvider room) async {
    try {
      await ApiService.instance.endRoom(widget.roomId);
    } catch (_) {
      // Best effort — we are leaving regardless.
    }
    await _leave();
  }

  void _showKickedDialog(String reason) {
    _room.clearKick();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Removed from room'),
        content: Text(reason),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context, false);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

/// Floating banner announcing joins with their custom entry effect.
class _EntryEffectBanner extends StatelessWidget {
  const _EntryEffectBanner({required this.room});
  final RoomProvider room;

  @override
  Widget build(BuildContext context) {
    if (room.entryEffects.isEmpty) return const SizedBox.shrink();
    final latest = room.entryEffects.first;
    if (DateTime.now().difference(latest.at) > const Duration(seconds: 4)) {
      return const SizedBox.shrink();
    }

    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      left: 24,
      right: 24,
      child: TweenAnimationBuilder<double>(
        key: ValueKey('${latest.user.id}-${latest.at.millisecondsSinceEpoch}'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, (1 - v) * -30), child: Opacity(opacity: v.clamp(0, 1), child: child)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              AppTheme.fromHex(null, fallback: AppTheme.primary).withValues(alpha: 0.9),
              AppTheme.accent.withValues(alpha: 0.85),
            ]),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.5), blurRadius: 20)],
          ),
          child: Row(
            children: [
              const Text('✨', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${latest.user.displayName} entered the room',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              Text(
                latest.effectId.replaceAll('effect_', '').toUpperCase(),
                style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.85), letterSpacing: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bridges the moderation sheet to RoomProvider.
class _Adapter implements RoomControllerAdapter {
  _Adapter(this.state);
  final _VoiceRoomScreenState state;

  @override
  void toggleMute(Seat seat) => state._room.toggleMuteFor(seat);

  @override
  void moveSeat(Seat seat, int toIndex) => state._room.moveToSeat(seat.userId!, toIndex);

  @override
  void removeFromSeat(Seat seat) {
    if (seat.userId != null) state._room.removeFromSeat(seat.userId!);
  }

  @override
  void makeModerator(Seat seat) {
    if (seat.userId != null) state._room.makeModerator(seat.userId!);
  }

  @override
  void removeModerator(Seat seat) {
    if (seat.userId != null) state._room.removeModerator(seat.userId!);
  }

  @override
  void kick(Seat seat, {bool ban = false}) {
    if (seat.userId != null) state._room.kickUser(seat.userId!, banReason: ban ? 'kicked' : null);
  }
}
