import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ui.dart';
import '../../../models/seat.dart';
import '../../../widgets/speaker_avatar.dart';

/// Host / moderator controls for one seated user.
///
/// mute · unmute · change seat · remove from seat · make moderator · kick
class ModerationSheet extends StatelessWidget {
  const ModerationSheet({super.key, required this.seat, required this.controller, this.isOwner = false});

  final Seat seat;
  final RoomControllerAdapter controller;
  final bool isOwner;

  static Future<void> show(BuildContext context, {required Seat seat, required RoomControllerAdapter controller, bool isOwner = false}) {
    return Ui.sheet(
      context,
      ModerationSheet(seat: seat, controller: controller, isOwner: isOwner),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = seat.user;
    final isMod = seat.role == RoomRole.moderator;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 18),
          Row(
            children: [
              SpeakerAvatar(user: user, size: 52, muted: seat.isMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.displayName ?? 'Unknown', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        seat.role.name.toUpperCase(),
                        if (user != null) 'LV.${user.level}',
                        if (seat.isMuted) 'MUTED',
                      ].join(' · '),
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _ActionRow(
            icon: seat.isMuted ? Icons.volume_up_rounded : Icons.mic_off_rounded,
            label: seat.isMuted ? 'Unmute' : 'Mute',
            color: seat.isMuted ? AppTheme.accent : AppTheme.danger,
            onTap: () {
              Navigator.pop(context);
              controller.toggleMute(seat);
            },
          ),
          _ActionRow(
            icon: Icons.swap_horiz_rounded,
            label: 'Change seat position',
            onTap: () {
              Navigator.pop(context);
              _showSeatPicker(context, seat);
            },
          ),
          if (!isMod)
            _ActionRow(
              icon: Icons.admin_panel_settings_outlined,
              label: isOwner ? 'Make moderator' : 'Moderator only',
              color: isOwner ? AppTheme.gold : AppTheme.textSecondary,
              onTap: isOwner
                  ? () {
                      Navigator.pop(context);
                      controller.makeModerator(seat);
                    }
                  : null,
            )
          else if (isOwner)
            _ActionRow(
              icon: Icons.remove_moderator_outlined,
              label: 'Remove moderator',
              onTap: () {
                Navigator.pop(context);
                controller.removeModerator(seat);
              },
            ),
          _ActionRow(
            icon: Icons.airline_seat_recline_normal_outlined,
            label: 'Remove from seat',
            onTap: () {
              Navigator.pop(context);
              controller.removeFromSeat(seat);
            },
          ),
          _ActionRow(
            icon: Icons.block_rounded,
            label: 'Kick & ban from room',
            color: AppTheme.danger,
            onTap: () {
              Navigator.pop(context);
              _confirmKick(context, seat, controller);
            },
          ),
        ],
      ),
    );
  }

  void _showSeatPicker(BuildContext context, Seat current) {
    Ui.sheet(
      context,
      Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Move to seat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 1; i < 9; i++)
                  ActionChip(
                    avatar: Icon(Icons.chair_outlined, size: 16, color: i == current.index ? Colors.white : AppTheme.textSecondary),
                    label: Text('Seat $i'),
                    backgroundColor: i == current.index ? AppTheme.primary : AppTheme.surfaceLight,
                    labelStyle: TextStyle(
                      color: i == current.index ? Colors.white : AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      if (i != current.index) controller.moveSeat(current, i);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmKick(BuildContext context, Seat seat, RoomControllerAdapter controller) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Remove this user?'),
        content: Text('${seat.user?.displayName ?? 'This user'} will leave the room immediately.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              controller.kick(seat, ban: true);
            },
            child: const Text('Kick & ban', style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label, required this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? (onTap == null ? AppTheme.textSecondary : AppTheme.textPrimary);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: onTap != null,
      leading: Icon(icon, color: effective, size: 22),
      title: Text(label, style: TextStyle(color: effective, fontWeight: FontWeight.w600)),
      trailing: onTap == null ? const Icon(Icons.lock_outline, size: 16, color: AppTheme.textSecondary) : null,
      onTap: onTap,
    );
  }
}

/// Decoupled moderation interface so the sheet never depends on RoomProvider.
abstract class RoomControllerAdapter {
  void toggleMute(Seat seat);
  void moveSeat(Seat seat, int toIndex);
  void removeFromSeat(Seat seat);
  void makeModerator(Seat seat);
  void removeModerator(Seat seat);
  void kick(Seat seat, {bool ban});
}
