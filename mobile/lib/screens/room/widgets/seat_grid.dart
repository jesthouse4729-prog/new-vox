import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/seat.dart';
import '../../../widgets/speaker_avatar.dart';

/// Grid of the 9 seats: host pinned at the top, the remaining 8 below.
///
/// Long-press a seat (host/moderator only) to open moderation actions.
class SeatGrid extends StatelessWidget {
  const SeatGrid({
    super.key,
    required this.seats,
    required this.voiceLevelOf,
    required this.isSpeaking,
    required this.myUserId,
    required this.canModerate,
    this.handQueueCount = 0,
    this.onSeatTap,
    this.onSeatLongPress,
    this.onEmptySeatTap,
  });

  final List<Seat> seats;
  final int Function(String userId) voiceLevelOf;
  final bool Function(String userId) isSpeaking;
  final String myUserId;
  final bool canModerate;
  final int handQueueCount;
  final void Function(Seat seat)? onSeatTap;
  final void Function(Seat seat)? onSeatLongPress;
  final void Function(int seatIndex)? onEmptySeatTap;

  @override
  Widget build(BuildContext context) {
    if (seats.isEmpty) return const SizedBox.shrink();

    final host = seats.first;
    final guests = seats.length > 1 ? seats.sublist(1) : const <Seat>[];

    return Column(
      children: [
        _SeatTile(
          seat: host,
          size: 86,
          voiceLevelOf: voiceLevelOf,
          isSpeaking: isSpeaking,
          isMe: host.userId == myUserId,
          canModerate: false, // you can't moderate the host
          isHostBadge: true,
          onTap: onSeatTap == null ? null : () => onSeatTap!(host),
          onLongPress: null,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.78,
            ),
            itemCount: guests.length + (canModerate ? 1 : 0),
            itemBuilder: (context, i) {
              if (i >= guests.length) {
                // "+ invite" affordance for the host: jump to the first free seat.
                return _AddSeatTile(onTap: () {
                  final free = guests.firstWhere((s) => s.isEmpty, orElse: () => guests.last);
                  if (!free.isEmpty) return;
                  if (onEmptySeatTap != null) onEmptySeatTap!(free.index);
                });
              }
              final seat = guests[i];
              return _SeatTile(
                seat: seat,
                size: 62,
                voiceLevelOf: voiceLevelOf,
                isSpeaking: isSpeaking,
                isMe: seat.userId == myUserId,
                canModerate: canModerate,
                isHostBadge: false,
                onTap: seat.isEmpty
                    ? () => onEmptySeatTap?.call(seat.index)
                    : () => onSeatTap?.call(seat),
                onLongPress: (canModerate && !seat.isEmpty) ? () => onSeatLongPress?.call(seat) : null,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SeatTile extends StatelessWidget {
  const _SeatTile({
    required this.seat,
    required this.size,
    required this.voiceLevelOf,
    required this.isSpeaking,
    required this.isMe,
    required this.canModerate,
    required this.isHostBadge,
    this.onTap,
    this.onLongPress,
  });

  final Seat seat;
  final double size;
  final int Function(String) voiceLevelOf;
  final bool Function(String) isSpeaking;
  final bool isMe;
  final bool canModerate;
  final bool isHostBadge;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final empty = seat.isEmpty;
    final uid = seat.userId;
    final speaking = uid != null && isSpeaking(uid);
    final level = uid != null ? voiceLevelOf(uid) : 0;
    final muted = seat.isMuted;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (empty)
                Container(
                  width: size + 8,
                  height: size + 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (onTap != null ? AppTheme.accent : Colors.white).withValues(alpha: onTap != null ? 0.5 : 0.14),
                      width: 1.5,
                    ),
                    color: Colors.white.withValues(alpha: 0.03),
                  ),
                  child: Icon(Icons.add, color: onTap != null ? AppTheme.accent : AppTheme.textSecondary, size: size * 0.4),
                )
              else
                SpeakerAvatar(
                  user: seat.user,
                  size: size,
                  speaking: speaking,
                  level: level,
                  muted: muted,
                  onTap: onTap,
                ),
              if (isHostBadge && !empty)
                Positioned(
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppTheme.gold, Color(0xFFFF6B35)]),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(color: AppTheme.gold.withValues(alpha: 0.5), blurRadius: 8),
                      ],
                    ),
                    child: const Text(
                      'HOST',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.6),
                    ),
                  ),
                ),
              if (seat.isLocked && empty)
                Positioned(
                  top: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(color: AppTheme.danger, shape: BoxShape.circle),
                    child: const Icon(Icons.lock, size: 10, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            empty ? 'Open' : (seat.user?.displayName ?? ''),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
              color: empty ? AppTheme.textSecondary : (isMe ? AppTheme.accent : AppTheme.textPrimary),
            ),
          ),
          if (!empty && seat.role == RoomRole.moderator) ...[
            const SizedBox(height: 2),
            Text(
              'MOD',
              style: TextStyle(fontSize: 8.5, color: AppTheme.textSecondary.withValues(alpha: 0.8), letterSpacing: 0.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddSeatTile extends StatelessWidget {
  const _AddSeatTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.accent.withValues(alpha: 0.5),
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
            ),
            child: const Icon(Icons.person_add_alt_1_outlined, color: AppTheme.accent, size: 22),
          ),
          const SizedBox(height: 6),
          const Text('Invite', style: TextStyle(fontSize: 11, color: AppTheme.accent)),
        ],
      ),
    );
  }
}
