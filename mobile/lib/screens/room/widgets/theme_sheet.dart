import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ui.dart';
import '../../../providers/room_provider.dart';

/// Host-only sheet to restyle the live room background (Step 4).
class ThemeSheet extends StatefulWidget {
  const ThemeSheet({super.key, required this.room});

  final RoomProvider room;

  static const presets = <(String, String, IconData, String, String)>[
    ('theme_default', 'Aurora', Icons.blur_on, '#6C5CE7', '#00D2A0'),
    ('theme_lion', 'Golden Lion', Icons.pets, '#FFC93C', '#FF6B35'),
    ('theme_ocean', 'Deep Ocean', Icons.waves, '#219EBC', '#00BBF9'),
    ('theme_neon', 'Neon Grid', Icons.grid_on, '#B14AED', '#00F5D4'),
    ('theme_stars', 'Starfall', Icons.auto_awesome, '#4A3FA0', '#FFD700'),
    ('theme_custom', 'My Wallpaper', Icons.image_outlined, '#8E54E9', '#219EBC'),
  ];

  @override
  State<ThemeSheet> createState() => _ThemeSheetState();
}

class _ThemeSheetState extends State<ThemeSheet> {
  late String _themeId;
  final _wallpaper = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _themeId = widget.room.state?.theme?.themeId ?? 'theme_default';
    _wallpaper.text = widget.room.state?.theme?.wallpaperUrl ?? '';
  }

  @override
  void dispose() {
    _wallpaper.dispose();
    super.dispose();
  }

  Future<void> _apply(String themeId, String primary, String accent) async {
    setState(() => _saving = true);
    await widget.room.updateTheme({
      'themeId': themeId,
      'primaryColor': primary,
      'accentColor': accent,
      if (themeId == 'theme_custom' && _wallpaper.text.trim().isNotEmpty)
        'wallpaperUrl': _wallpaper.text.trim(),
      if (themeId != 'theme_custom' && themeId != 'theme_default')
        'animationAsset': 'assets/themes/$themeId.json',
      if (themeId == 'theme_default') 'animationAsset': null,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context);
    Ui.toast(context, 'Room theme updated ✨');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
          ),
          const SizedBox(height: 18),
          const Row(
            children: [
              Icon(Icons.palette_outlined, color: AppTheme.gold),
              SizedBox(width: 8),
              Text('Room theme', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Changes are broadcast to everyone in the room instantly.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.15,
            ),
            itemCount: ThemeSheet.presets.length,
            itemBuilder: (context, i) {
              final (id, label, icon, primary, accent) = ThemeSheet.presets[i];
              final selected = _themeId == id;
              final c1 = AppTheme.fromHex(primary);
              final c2 = AppTheme.fromHex(accent, fallback: AppTheme.accent);

              return GestureDetector(
                onTap: () => setState(() => _themeId = id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(colors: [c1.withValues(alpha: 0.75), c2.withValues(alpha: 0.55)]),
                    border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2.5),
                    boxShadow: selected ? [BoxShadow(color: c1.withValues(alpha: 0.6), blurRadius: 16)] : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: Colors.white, size: 26),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                        ),
                      ),
                      if (selected)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Icon(Icons.check_circle, color: Colors.white, size: 16),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (_themeId == 'theme_custom') ...[
            const SizedBox(height: 16),
            TextField(
              controller: _wallpaper,
              decoration: const InputDecoration(
                hintText: 'Wallpaper image URL',
                prefixIcon: Icon(Icons.link, size: 18, color: AppTheme.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _saving ? null : () {
              final preset = ThemeSheet.presets.firstWhere((p) => p.$1 == _themeId);
              _apply(preset.$1, preset.$4, preset.$5);
            },
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Apply theme'),
          ),
        ],
      ),
    );
  }
}
