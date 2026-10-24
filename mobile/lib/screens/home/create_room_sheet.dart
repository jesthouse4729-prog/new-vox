import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../providers/room_list_provider.dart';

/// Bottom sheet: configure and launch a new voice room.
class CreateRoomSheet extends StatefulWidget {
  const CreateRoomSheet({super.key});

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();

  String _topic = 'General';
  int _privacy = 1;
  String _themeId = 'theme_default';

  static const _topics = ['General', 'Music', 'Gaming', 'Tech', 'Relationships', 'Business', 'Chill', 'Language'];

  static const _themes = <(String, String, IconData)>[
    ('theme_default', 'Default', Icons.blur_on),
    ('theme_lion', 'Lion', Icons.pets),
    ('theme_ocean', 'Ocean', Icons.waves),
    ('theme_neon', 'Neon Grid', Icons.grid_on),
    ('theme_stars', 'Stars', Icons.auto_awesome),
    ('theme_custom', 'Wallpaper', Icons.image_outlined),
  ];

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    if (title.length < 3) {
      Ui.snack(context, 'Title must be at least 3 characters', error: true);
      return;
    }

    final selected = _themes.firstWhere((t) => t.$1 == _themeId);
    final theme = {
      'themeId': _themeId,
      'primaryColor': _themeId == 'theme_lion' ? '#FFC93C' : _themeId == 'theme_ocean' ? '#219EBC' : '#6C5CE7',
      'accentColor': _themeId == 'theme_lion' ? '#FF6B35' : _themeId == 'theme_ocean' ? '#00BBF9' : '#00D2A0',
      if (_themeId != 'theme_default') 'animationAsset': 'assets/themes/$_themeId.json',
      'musicBoxEnabled': false,
    };
    assert(selected.$1 == _themeId);

    final res = await context.read<RoomListProvider>().createRoom(
          title: title,
          description: _description.text.trim(),
          topic: _topic,
          privacy: _privacy,
          theme: theme,
        );

    if (!mounted) return;
    if (res == null) {
      Ui.snack(context, context.read<RoomListProvider>().error ?? 'Could not create room', error: true);
      return;
    }
    Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final creating = context.watch<RoomListProvider>().creating;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Start a room', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: _title,
                maxLength: 60,
                decoration: const InputDecoration(hintText: 'Room title', counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLines: 2,
                maxLength: 300,
                decoration: const InputDecoration(hintText: 'Description (optional)', counterText: ''),
              ),
              const SizedBox(height: 16),
              const Text('Topic', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _topics)
                    ChoiceChip(
                      label: Text(t),
                      selected: _topic == t,
                      onSelected: (_) => setState(() => _topic = t),
                      selectedColor: AppTheme.primary,
                      backgroundColor: AppTheme.surfaceLight,
                      labelStyle: TextStyle(
                        color: _topic == t ? Colors.white : AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Room theme', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              const SizedBox(height: 8),
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _themes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final (id, label, icon) = _themes[i];
                    final selected = _themeId == id;
                    return GestureDetector(
                      onTap: () => setState(() => _themeId = id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 78,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? AppTheme.accent : Colors.white12,
                            width: selected ? 2 : 1,
                          ),
                          color: selected ? AppTheme.accent.withValues(alpha: 0.12) : AppTheme.surfaceLight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, color: selected ? AppTheme.accent : AppTheme.textSecondary, size: 26),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: selected ? AppTheme.accent : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
              const Text('Who can join', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final (value, label, icon) in const [
                    (1, 'Public', Icons.public),
                    (2, 'Social', Icons.groups_outlined),
                    (3, 'Private', Icons.lock_outline),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          avatar: Icon(icon, size: 16, color: _privacy == value ? Colors.white : AppTheme.textSecondary),
                          selected: _privacy == value,
                          onSelected: (_) => setState(() => _privacy = value),
                          selectedColor: AppTheme.primary,
                          backgroundColor: AppTheme.surfaceLight,
                          labelStyle: TextStyle(
                            color: _privacy == value ? Colors.white : AppTheme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: creating ? null : _create,
                child: creating
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Go live'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
