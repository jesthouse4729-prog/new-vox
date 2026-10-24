import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ui.dart';
import '../../../models/gift.dart';
import '../../../providers/gift_provider.dart';

/// Bottom sheet gift catalogue: pick gift, set quantity, send.
class GiftPanel extends StatefulWidget {
  const GiftPanel({super.key, this.receiverId, this.receiverName = 'the host'});

  final String? receiverId;
  final String receiverName;

  @override
  State<GiftPanel> createState() => _GiftPanelState();
}

class _GiftPanelState extends State<GiftPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gifts = context.read<GiftProvider>();
      if (gifts.catalog.isEmpty) gifts.loadCatalog();
    });
  }

  @override
  Widget build(BuildContext context) {
    final gifts = context.watch<GiftProvider>();
    final selected = gifts.selectedGift;

    return Container(
      height: MediaQuery.of(context).size.height * 0.62,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        children: [
          Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text('🎁', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              const Text('Send a gift', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              if (gifts.error != null)
                Flexible(
                  child: Text(
                    gifts.error!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.danger, fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('to ${widget.receiverName}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          ),
          const SizedBox(height: 14),

          if (gifts.loading)
            const Expanded(child: Center(child: CircularProgressIndicator(color: AppTheme.accent)))
          else if (gifts.catalog.isEmpty)
            const Expanded(child: Center(child: Text('No gifts available', style: TextStyle(color: AppTheme.textSecondary))))
          else
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.76,
                ),
                itemCount: gifts.catalog.length,
                itemBuilder: (context, i) {
                  final gift = gifts.catalog[i];
                  final isSelected = gifts.selectedIndex == i;
                  return GestureDetector(
                    onTap: () => gifts.select(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? AppTheme.gold : Colors.transparent,
                          width: 2,
                        ),
                        boxShadow: isSelected
                            ? [BoxShadow(color: AppTheme.gold.withValues(alpha: 0.3), blurRadius: 12)]
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(gift.emoji, style: const TextStyle(fontSize: 30)),
                          const SizedBox(height: 4),
                          Text(
                            gift.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '🪙 ${Ui.formatCoins(gift.coinPrice)}',
                              style: const TextStyle(fontSize: 10, color: AppTheme.gold, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 12),
          if (selected != null) ...[
            Row(
              children: [
                Text('${selected.emoji} ${selected.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                Text('· ${selected.rarity.toUpperCase()}', style: TextStyle(fontSize: 11, color: _rarity(selected.rarity))),
                const Spacer(),
                const Text('Qty', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                const SizedBox(width: 8),
                _qtyBtn(Icons.remove, () => gifts.setQuantity(gifts.quantity - 1)),
                SizedBox(
                  width: 42,
                  child: Text(
                    '${gifts.quantity}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                _qtyBtn(Icons.add, () => gifts.setQuantity(gifts.quantity + 1)),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: gifts.sending
                  ? null
                  : () async {
                      final ok = await gifts.send(receiverId: widget.receiverId);
                      if (!context.mounted) return;
                      if (ok) {
                        Navigator.pop(context);
                        Ui.toast(context, 'Gift sent 🎉');
                      } else {
                        Ui.snack(context, gifts.error ?? 'Gift failed', error: true);
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: Colors.black),
              icon: gifts.sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.card_giftcard_rounded),
              label: Text('Send · 🪙 ${Ui.formatCoins(gifts.estimatedCost)}'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppTheme.surfaceLight,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white12),
          ),
          child: Icon(icon, size: 16),
        ),
      );

  static Color _rarity(String r) => switch (r) {
        'legendary' => AppTheme.gold,
        'epic' => const Color(0xFFB14AED),
        'rare' => const Color(0xFF2196F3),
        _ => AppTheme.accent,
      };
}
