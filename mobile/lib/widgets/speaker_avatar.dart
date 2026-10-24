import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/app_user.dart';
import '../models/seat.dart';

/// Cosmetics registry — ids come from the server (user.customization).
class AvatarFrames {
  static const Map<String, (Color, Color, double)> _registry = {
    'frame_none': (Colors.transparent, Colors.transparent, 0),
    'frame_flame': (Color(0xFFFF6B35), Color(0xFFFFC93C), 3),
    'frame_neon': (Color(0xFF00F5D4), Color(0xFF00BBF9), 3),
    'frame_royal': (Color(0xFFFFD700), Color(0xFFB8860B), 4),
    'frame_ice': (Color(0xFF8ECAE6), Color(0xFF219EBC), 3),
    'frame_rose': (Color(0xFFFF4D6D), Color(0xFFFF8FA3), 3),
  };

  static (Color, Color, double) of(String id) => _registry[id] ?? _registry['frame_none']!;
  static bool isAnimated(String id) => id == 'frame_flame' || id == 'frame_neon';
}

class EntryEffects {
  /// id -> label shown in the profile customisation sheet.
  static const Map<String, String> labels = {
    'effect_none': 'None',
    'effect_rocket': 'Rocket Launch',
    'effect_confetti': 'Confetti Burst',
    'effect_lightning': 'Lightning Strike',
    'effect_gold_rain': 'Golden Rain',
    'effect_hearts': 'Flying Hearts',
  };
}

/// Round avatar with an optional decorative frame, a pulsing "speaking"
/// ring driven by volume level, and a mute badge (Step 4).
class SpeakerAvatar extends StatefulWidget {
  const SpeakerAvatar({
    super.key,
    required this.user,
    this.size = 64,
    this.speaking = false,
    this.level = 0,
    this.muted = false,
    this.showOnlineDot = false,
    this.onTap,
    this.role,
  });

  final AppUser? user;
  final double size;
  final bool speaking;
  final int level; // 0..100
  final bool muted;
  final bool showOnlineDot;
  final VoidCallback? onTap;
  final RoomRole? role;

  @override
  State<SpeakerAvatar> createState() => _SpeakerAvatarState();
}

class _SpeakerAvatarState extends State<SpeakerAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(covariant SpeakerAvatar old) {
    super.didUpdateWidget(old);
    if (widget.speaking && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.speaking && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.speaking) _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final (c1, c2, stroke) = AvatarFrames.of(user?.avatarFrameId ?? 'frame_none');
    final ringStrength = widget.speaking ? (0.35 + (widget.level / 100) * 0.65).clamp(0.0, 1.0) : 0.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final glow = widget.speaking ? _pulse.value : 0.0;
          return Container(
            width: widget.size + 14,
            height: widget.size + 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: widget.speaking
                  ? [
                      BoxShadow(
                        color: AppTheme.speaking.withValues(alpha: (0.35 + glow * 0.35) * ringStrength),
                        blurRadius: 16 + glow * 10,
                        spreadRadius: 2 + glow * 4,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Rotating/pulsing speaking ring
                Container(
                  width: widget.size + 8,
                  height: widget.size + 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: widget.speaking
                        ? SweepGradient(
                            colors: [
                              AppTheme.speaking.withValues(alpha: 0.2 + glow * 0.6),
                              Colors.white.withValues(alpha: 0.9),
                              AppTheme.speaking.withValues(alpha: 0.2 + glow * 0.6),
                            ],
                            transform: GradientRotation(glow * 6.28),
                          )
                        : null,
                    border: widget.speaking
                        ? null
                        : Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1.5),
                  ),
                ),
                // Decorative avatar frame
                Container(
                  width: widget.size + 4,
                  height: widget.size + 4,
                  padding: EdgeInsets.all(stroke),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: stroke > 0 ? LinearGradient(colors: [c1, c2]) : null,
                  ),
                  child: Container(
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppTheme.surface),
                    child: ClipOval(child: _buildImage(user)),
                  ),
                ),
                // Mute badge
                if (widget.muted)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTheme.danger,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.bg, width: 2),
                      ),
                      child: Icon(Icons.mic_off_rounded, size: widget.size * 0.24, color: Colors.white),
                    ),
                  ),
                // Level bar under the avatar
                if (widget.speaking && widget.level > 0)
                  Positioned(
                    bottom: -2,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        width: widget.size * 0.7,
                        height: 4,
                        child: LinearProgressIndicator(
                          value: widget.level / 100,
                          backgroundColor: Colors.white.withValues(alpha: 0.15),
                          valueColor: const AlwaysStoppedAnimation(AppTheme.speaking),
                          minHeight: 4,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildImage(AppUser? user) {
    final url = user?.avatarUrl ?? '';
    if (url.isEmpty) {
      return Container(
        color: AppTheme.surfaceLight,
        width: widget.size,
        height: widget.size,
        child: Icon(Icons.person, size: widget.size * 0.6, color: AppTheme.textSecondary),
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: AppTheme.surfaceLight),
      errorWidget: (_, __, ___) => Container(
        color: AppTheme.surfaceLight,
        child: Icon(Icons.person, size: widget.size * 0.6, color: AppTheme.textSecondary),
      ),
    );
  }
}
