import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../core/theme/app_theme.dart';
import '../models/gift.dart';
import '../providers/gift_provider.dart';

/// Renders queued gift animations on top of the room.
///
///  * `overlay`    -> bottom banner (sender -> receiver + coin value)
///  * `fullscreen` -> full-screen Lottie (Lion / Car / Diamond / Jet)
///  * combo count  -> "x12" badge fed by `gift:combo`
class GiftAnimationOverlay extends StatelessWidget {
  const GiftAnimationOverlay({super.key, required this.queue, this.onComplete});

  final List<GiftAnimation> queue;
  final void Function(GiftAnimation anim)? onComplete;

  @override
  Widget build(BuildContext context) {
    if (queue.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: Stack(
        children: [
          for (final anim in queue)
            if (anim.event.gift.isFullscreen) _FullScreenGift(anim: anim, onComplete: onComplete) else const SizedBox.shrink(),
          // Stack the smaller banners at the bottom.
          Positioned(
            left: 12,
            right: 12,
            bottom: 140,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final anim in queue.reversed.take(4).toList().reversed)
                  if (!anim.event.gift.isFullscreen)
                    _BannerGift(anim: anim, onComplete: onComplete),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FullScreenGift extends StatefulWidget {
  const _FullScreenGift({required this.anim, this.onComplete});
  final GiftAnimation anim;
  final void Function(GiftAnimation)? onComplete;

  @override
  State<_FullScreenGift> createState() => _FullScreenGiftState();
}

class _FullScreenGiftState extends State<_FullScreenGift> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    _pop.forward();
    // Auto-dismiss after the animation window.
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) widget.onComplete?.call(widget.anim);
    });
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gift = widget.anim.event.gift;
    final asset = gift.animationAsset;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.35),
        child: Center(
          child: ScaleTransition(
            scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.8,
                  height: MediaQuery.of(context).size.width * 0.8,
                  child: asset != null && asset.endsWith('.json')
                      ? Lottie.asset(
                          asset,
                          repeat: true,
                          errorBuilder: (_, __, ___) => _EmojiFallback(gift: gift, size: 140),
                        )
                      : _EmojiFallback(gift: gift, size: 140),
                ),
                const SizedBox(height: 8),
                _GiftCaption(anim: widget.anim),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BannerGift extends StatelessWidget {
  const _BannerGift({required this.anim, this.onComplete});
  final GiftAnimation anim;
  final void Function(GiftAnimation)? onComplete;

  @override
  Widget build(BuildContext context) {
    final gift = anim.event.gift;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            _rarityColor(gift.rarity).withValues(alpha: 0.9),
            _rarityColor(gift.rarity).withValues(alpha: 0.55),
          ],
        ),
        boxShadow: [
          BoxShadow(color: _rarityColor(gift.rarity).withValues(alpha: 0.4), blurRadius: 18),
        ],
      ),
      child: Row(
        children: [
          Hero(
            tag: 'gift_${anim.hashCode}_${gift.giftId}',
            child: Text(gift.emoji, style: const TextStyle(fontSize: 30)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${anim.event.senderName} sent ${gift.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white),
                ),
                Text(
                  '${anim.event.quantity} x ${gift.coinPrice} coins',
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
            ),
          ),
          _ComboBadge(count: anim.comboCount),
        ],
      ),
    );
  }
}

class _ComboBadge extends StatelessWidget {
  const _ComboBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        'x$count',
        style: const TextStyle(
          color: AppTheme.gold,
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _GiftCaption extends StatelessWidget {
  const _GiftCaption({required this.anim});
  final GiftAnimation anim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        children: [
          Text(
            '${anim.event.senderName}  →  ${anim.event.receiverName}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.white),
          ),
          Text(
            '${anim.event.gift.name}  ·  ${anim.event.totalCoins} coins',
            style: const TextStyle(color: AppTheme.gold, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmojiFallback extends StatelessWidget {
  const _EmojiFallback({required this.gift, required this.size});
  final Gift gift;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1.15),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: Text(gift.emoji, style: TextStyle(fontSize: size)),
    );
  }
}

Color _rarityColor(String rarity) {
  switch (rarity) {
    case 'legendary':
      return const Color(0xFFFFD700);
    case 'epic':
      return const Color(0xFFB14AED);
    case 'rare':
      return const Color(0xFF2196F3);
    default:
      return const Color(0xFF00D2A0);
  }
}
