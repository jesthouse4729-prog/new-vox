import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/speaker_avatar.dart';

/// Profile + cosmetics: avatar frame and custom join entry effect (Step 4).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _frames = <(String, String, int)>[
    ('frame_none', 'No frame', 0),
    ('frame_flame', 'Flame', 200),
    ('frame_neon', 'Neon', 250),
    ('frame_royal', 'Royal', 500),
    ('frame_ice', 'Ice', 300),
    ('frame_rose', 'Rose', 350),
  ];

  bool _saving = false;

  Future<void> _apply({String? frameId, String? effectId}) async {
    final auth = context.read<AuthProvider>();
    final current = auth.user;

    final nextFrame = frameId ?? current.avatarFrameId;
    final nextEffect = effectId ?? current.entryEffectId;

    setState(() => _saving = true);
    try {
      await ApiService.instance.post('/api/users/me/customization', body: {
        'avatarFrameId': nextFrame,
        'entryEffectId': nextEffect,
      });
      auth.applyCustomization(frameId: nextFrame, effectId: nextEffect);
      if (mounted) Ui.toast(context, 'Look updated ✨');
    } on ApiException catch (e) {
      // Endpoint is optional server-side; fall back to local-only preview.
      auth.applyCustomization(frameId: nextFrame, effectId: nextEffect);
      if (mounted) Ui.snack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Center(
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  SpeakerAvatar(
                    user: user,
                    size: 92,
                    speaking: false,
                  ),
                  Positioned(
                    bottom: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.accent]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('LV.${user.level}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Center(
              child: Text(user.displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            Center(
              child: Text('@${user.username}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5)),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                _stat('🪙 Coins', Ui.formatCoins(user.coins)),
                const SizedBox(width: 10),
                _stat('💎 Diamonds', Ui.formatCoins(user.diamonds)),
                const SizedBox(width: 10),
                _stat('⭐ Points', Ui.formatCoins(user.points)),
              ],
            ),
            const SizedBox(height: 26),
            const Row(
              children: [
                Icon(Icons.face_retouching_natural, size: 18, color: AppTheme.gold),
                SizedBox(width: 8),
                Text('Avatar frame', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Wraps your avatar everywhere you appear.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5)),
            const SizedBox(height: 12),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _frames.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final (id, label, price) = _frames[i];
                  final selected = user.avatarFrameId == id;
                  return GestureDetector(
                    onTap: _saving ? null : () => _apply(frameId: id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 96,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? AppTheme.accent : Colors.white10,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SpeakerAvatar(
                            user: user,
                            size: 46,
                            speaking: selected,
                          ),
                          const SizedBox(height: 8),
                          Text(label,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            price == 0 ? 'FREE' : '🪙 $price',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: price == 0 ? AppTheme.accent : AppTheme.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 28),
            const Row(
              children: [
                Icon(Icons.auto_awesome, size: 18, color: AppTheme.gold),
                SizedBox(width: 8),
                Text('Entry effect', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Plays for everyone when you join a voice room.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5)),
            const SizedBox(height: 12),
            for (final entry in EntryEffects.labels.entries)
              _effectTile(entry.key, entry.value, user.entryEffectId == entry.key),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11.5)),
              const SizedBox(height: 5),
              Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      );

  Widget _effectTile(String id, String label, bool selected) {
    final icons = {
      'effect_none': Icons.block,
      'effect_rocket': Icons.rocket_launch_outlined,
      'effect_confetti': Icons.celebration_outlined,
      'effect_lightning': Icons.bolt,
      'effect_gold_rain': Icons.savings_outlined,
      'effect_hearts': Icons.favorite_outline,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? AppTheme.gold : Colors.white10, width: selected ? 1.6 : 1),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: (selected ? AppTheme.gold : AppTheme.textSecondary).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icons[id] ?? Icons.auto_awesome,
              color: selected ? AppTheme.gold : AppTheme.textSecondary, size: 20),
        ),
        title: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? AppTheme.gold : AppTheme.textPrimary)),
        trailing: selected
            ? const Icon(Icons.check_circle, color: AppTheme.gold, size: 20)
            : const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
        onTap: _saving ? null : () => _apply(effectId: id),
      ),
    );
  }
}
