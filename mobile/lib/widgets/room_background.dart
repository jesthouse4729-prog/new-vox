import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../core/theme/app_theme.dart';
import '../models/room_state.dart';

/// Animated room background themes (Step 4).
///
/// `themeId` drives a built-in animated layer; `theme_custom` falls back to
/// [RoomTheme.wallpaperUrl].
class RoomBackground extends StatelessWidget {
  const RoomBackground({super.key, required this.theme, this.opacity = 1});

  final RoomTheme? theme;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final primary = AppTheme.fromHex(t?.primaryColor, fallback: AppTheme.primary);
    final accent = AppTheme.fromHex(t?.accentColor, fallback: AppTheme.accent);

    return Opacity(
      opacity: opacity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Base gradient always present.
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  primary.withValues(alpha: 0.45),
                  AppTheme.bg,
                  accent.withValues(alpha: 0.20),
                ],
              ),
            ),
          ),
          _buildLayer(t, primary, accent),
        ],
      ),
    );
  }

  Widget _buildLayer(RoomTheme? t, Color primary, Color accent) {
    final id = t?.themeId ?? 'theme_default';

    // Custom wallpaper uploaded by the host.
    if (id == 'theme_custom' && (t?.wallpaperUrl?.isNotEmpty ?? false)) {
      return CachedNetworkImage(
        imageUrl: t!.wallpaperUrl!,
        fit: BoxFit.cover,
        placeholder: (_, __) => const SizedBox.shrink(),
        errorWidget: (_, __, ___) => const SizedBox.shrink(),
      );
    }

    final asset = t?.animationAsset;
    if (asset != null && asset.isNotEmpty) {
      return Opacity(
        opacity: 0.55,
        child: Lottie.asset(
          asset,
          fit: BoxFit.cover,
          repeat: true,
          errorBuilder: (_, __, ___) => _FallbackAnimation(id: id),
        ),
      );
    }

    return _FallbackAnimation(id: id);
  }
}

/// Built-in animated layers used when the server sends no Lottie asset.
class _FallbackAnimation extends StatefulWidget {
  const _FallbackAnimation({required this.id});
  final String id;

  @override
  State<_FallbackAnimation> createState() => _FallbackAnimationState();
}

class _FallbackAnimationState extends State<_FallbackAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.id) {
      case 'theme_lion':
        return AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Stack(
            alignment: Alignment.center,
            children: [
              // Radiating golden mane.
              Transform.rotate(
                angle: _c.value * 6.28,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        const Color(0xFFFFC93C).withValues(alpha: 0.25),
                        Colors.transparent,
                        const Color(0xFFFF6B35).withValues(alpha: 0.20),
                        Colors.transparent,
                        const Color(0xFFFFC93C).withValues(alpha: 0.25),
                      ],
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: (0.12 + 0.08 * (0.5 + 0.5 * (_c.value * 6 % 1))).clamp(0.0, 1.0),
                child: const Text('🦁', style: TextStyle(fontSize: 180)),
              ),
            ],
          ),
        );

      case 'theme_ocean':
        return AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _WavePainter(_c.value, const Color(0xFF00BBF9))),
        );

      case 'theme_neon':
        return AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _GridPainter(_c.value, const Color(0xFF00F5D4))),
        );

      case 'theme_stars':
        return AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _StarPainter(_c.value)),
        );

      default:
        // Soft moving blobs — the neutral default.
        return AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = _c.value;
            return Stack(
              children: [
                Positioned(
                  left: 60 + 40 * math.sin(t * 6.28),
                  top: 80 + 30 * math.cos(t * 6.28),
                  child: _blob(const Color(0xFF6C5CE7), 220),
                ),
                Positioned(
                  right: 40 + 50 * math.cos(t * 6.28),
                  bottom: 160 + 40 * math.sin(t * 6.28),
                  child: _blob(const Color(0xFF00D2A0), 180),
                ),
              ],
            );
          },
        );
    }
  }

  Widget _blob(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: 0.35), Colors.transparent]),
        ),
      );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var w = 0; w < 3; w++) {
      final path = Path();
      final baseY = size.height * (0.55 + w * 0.14);
      path.moveTo(0, baseY);
      for (var x = 0.0; x <= size.width; x += 12) {
        final y = baseY + (26 + w * 10) * math.sin((x / 120) + t * 6.28 + w);
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.close();
      paint.color = color.withValues(alpha: 0.10 + w * 0.03);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.t != t;
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    const step = 40.0;
    final shift = (t * step) % step;
    for (var x = -shift; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = -shift; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.t != t;
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    const count = 60;
    for (var i = 0; i < count; i++) {
      final seed = i * 37.0;
      final x0 = ((math.sin(seed) * 0.5 + 0.5) * size.width + i * 13) % size.width;
      final y0 = ((i * 61) % size.height).toDouble();
      final twinkle = 0.3 + 0.7 * math.sin(seed + t * 6.28).abs();
      paint.color = Colors.white.withValues(alpha: twinkle * 0.7);
      canvas.drawCircle(Offset(x0, y0), 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => old.t != t;
}
