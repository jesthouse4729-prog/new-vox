import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/app_user.dart';
import '../../../widgets/speaker_avatar.dart';

/// Audience-facing bar: shows how many people raised a hand.
/// Host view: expands into the approval queue.
class HandQueuePanel extends StatelessWidget {
  const HandQueuePanel({
    super.key,
    required this.queue,
    required this.isHost,
    required this.onApprove,
    required this.onDecline,
    this.myUserId = '',
    this.onMyToggle,
  });

  final List<AppUser> queue;
  final bool isHost;
  final void Function(AppUser user) onApprove;
  final void Function(AppUser user) onDecline;
  final String myUserId;
  final VoidCallback? onMyToggle;

  @override
  Widget build(BuildContext context) {
    final raisedByMe = queue.any((u) => u.id == myUserId);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text('✋', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  queue.isEmpty
                      ? 'No one has raised a hand'
                      : '${queue.length} raised hand${queue.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              if (!isHost && onMyToggle != null)
                TextButton(
                  onPressed: onMyToggle,
                  style: TextButton.styleFrom(
                    backgroundColor: raisedByMe ? AppTheme.danger : AppTheme.gold,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    raisedByMe ? 'Lower hand' : 'Raise hand',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: raisedByMe ? Colors.white : Colors.black,
                    ),
                  ),
                ),
            ],
          ),
          if (isHost && queue.isNotEmpty) ...[
            const Divider(height: 16, color: Colors.white12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: queue.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                itemBuilder: (context, i) {
                  final user = queue[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: SpeakerAvatar(user: user, size: 36),
                    title: Text(user.displayName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('LV.${user.level}', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _btn(
                          icon: Icons.close,
                          color: AppTheme.danger,
                          onTap: () => onDecline(user),
                        ),
                        const SizedBox(width: 8),
                        _btn(
                          icon: Icons.check,
                          color: AppTheme.accent,
                          filled: true,
                          onTap: () => onApprove(user),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _btn({required IconData icon, required Color color, required VoidCallback onTap, bool filled = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Icon(icon, size: 18, color: filled ? Colors.white : color),
      ),
    );
  }
}
