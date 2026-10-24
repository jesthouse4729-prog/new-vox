import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../models/wallet.dart';
import '../../providers/wallet_provider.dart';

/// In-app wallet: balances, top-up packs, purchase history, host earnings.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<WalletProvider>().loadAll());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppTheme.accent,
          labelColor: AppTheme.accent,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(text: 'Top up'),
            Tab(text: 'History'),
            Tab(text: 'Earnings'),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: Column(
          children: [
            _balanceCard(wallet),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _TopUpTab(wallet: wallet),
                  _HistoryTab(wallet: wallet),
                  _EarningsTab(wallet: wallet),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _balanceCard(WalletProvider wallet) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF6C5CE7), Color(0xFF3B2FA0)]),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: AppTheme.primary.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Coin balance', style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 4),
                Text(
                  '🪙 ${Ui.formatCoins(wallet.wallet.coins)}',
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _mini('💎 ${Ui.formatCoins(wallet.wallet.diamonds)}'),
                    const SizedBox(width: 8),
                    _mini('⭐ ${Ui.formatCoins(wallet.wallet.points)} pts'),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('Est. value', style: TextStyle(color: Colors.white70, fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                '\$${wallet.wallet.pointsValueUsd.toStringAsFixed(2)}',
                style: const TextStyle(color: AppTheme.gold, fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                'Pending: ${wallet.wallet.pendingPoints}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

// ---------------------------------------------------------------------------
// TOP UP
// ---------------------------------------------------------------------------
class _TopUpTab extends StatelessWidget {
  const _TopUpTab({required this.wallet});
  final WalletProvider wallet;

  @override
  Widget build(BuildContext context) {
    if (wallet.loading && wallet.packages.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.accent));
    }

    return RefreshIndicator(
      color: AppTheme.accent,
      onRefresh: wallet.loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
        children: [
          if (wallet.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(wallet.error!, style: const TextStyle(color: AppTheme.danger)),
            ),
          const Text('Buy coins', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Coins are used to send virtual gifts. Purchases are added to your history.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          for (final pack in wallet.packages) _PackCard(pack: pack, wallet: wallet),
          const SizedBox(height: 20),
          const Text(
            'Payments are processed by your configured gateway (Stripe / Razorpay / Play Billing).',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack, required this.wallet});
  final CoinPackage pack;
  final WalletProvider wallet;

  @override
  Widget build(BuildContext context) {
    final highlighted = pack.bonus > 0 && pack.coins >= 3000;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlighted ? AppTheme.gold.withValues(alpha: 0.6) : Colors.white10,
          width: highlighted ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: highlighted
                    ? [AppTheme.gold, const Color(0xFFFF6B35)]
                    : [AppTheme.primary, AppTheme.accent],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Center(child: Text('🪙', style: TextStyle(fontSize: 24))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${Ui.formatCoins(pack.coins)} coins',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                    ),
                    if (pack.bonus > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${pack.bonus} bonus',
                          style: const TextStyle(fontSize: 10.5, color: AppTheme.accent, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  pack.bonus > 0 ? 'Total ${Ui.formatCoins(pack.totalCoins)}' : 'One-time purchase',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: wallet.busy
                ? null
                : () async {
                    // In production: launch the payment sheet first, then call
                    // purchase() with the gateway reference on webhook success.
                    final ok = await wallet.purchase(pack);
                    if (!context.mounted) return;
                    Ui.snack(
                      context,
                      ok ? 'Added ${Ui.formatCoins(pack.totalCoins)} coins 🪙' : (wallet.error ?? 'Purchase failed'),
                      error: !ok,
                    );
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: highlighted ? AppTheme.gold : AppTheme.primary,
              foregroundColor: highlighted ? Colors.black : Colors.white,
              minimumSize: const Size(96, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: wallet.busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(pack.priceLabel),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// HISTORY
// ---------------------------------------------------------------------------
class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.wallet});
  final WalletProvider wallet;

  @override
  Widget build(BuildContext context) {
    if (wallet.history.isEmpty) {
      return RefreshIndicator(
        color: AppTheme.accent,
        onRefresh: wallet.loadAll,
        child: ListView(
          children: const [
            SizedBox(height: 90),
            Center(child: Text('🧾', style: TextStyle(fontSize: 52))),
            SizedBox(height: 10),
            Center(
              child: Text('No transactions yet', style: TextStyle(color: AppTheme.textSecondary)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppTheme.accent,
      onRefresh: wallet.loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
        itemCount: wallet.history.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
        itemBuilder: (context, i) {
          final t = wallet.history[i];
          final (icon, color) = switch (t.type) {
            'topup' => (Icons.add_circle_outline, AppTheme.accent),
            'gift_sent' => (Icons.card_giftcard_rounded, AppTheme.danger),
            'gift_received' => (Icons.receipt_long_outlined, AppTheme.gold),
            'withdrawal' => (Icons.outbox_outlined, AppTheme.primary),
            _ => (Icons.swap_horiz_outlined, AppTheme.textSecondary),
          };

          return ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            title: Text(t.description.isEmpty ? t.type : t.description,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: Text(
              '${t.type} · ${Ui.timeAgo(t.createdAt)} · bal ${Ui.formatCoins(t.balanceAfter)}',
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
            ),
            trailing: Text(
              '${t.isCredit ? '+' : ''}${Ui.formatCoins(t.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: t.isCredit ? AppTheme.accent : AppTheme.danger,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// EARNINGS (host)
// ---------------------------------------------------------------------------
class _EarningsTab extends StatelessWidget {
  const _EarningsTab({required this.wallet});
  final WalletProvider wallet;

  @override
  Widget build(BuildContext context) {
    final w = wallet.wallet;
    final summary = wallet.earningsSummary;

    return RefreshIndicator(
      color: AppTheme.accent,
      onRefresh: wallet.loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
        children: [
          Row(
            children: [
              _statCard('Points', Ui.formatCoins(w.points), AppTheme.gold),
              const SizedBox(width: 10),
              _statCard('Diamonds', Ui.formatCoins(w.diamonds), AppTheme.accent),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statCard('Last 30 days', '${summary['points'] ?? 0}', AppTheme.primary),
              const SizedBox(width: 10),
              _statCard('Gifts', '${summary['count'] ?? 0}', const Color(0xFFB14AED)),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 6),
                Text(
                  '${w.coinsPerPoint} points = \$1.00 · minimum ${w.withdrawMinimumPoints} points',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: (w.points / w.withdrawMinimumPoints).clamp(0, 1),
                  backgroundColor: AppTheme.surfaceLight,
                  valueColor: const AlwaysStoppedAnimation(AppTheme.gold),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 8),
                Text(
                  w.canWithdraw
                      ? 'You can withdraw now 🎉'
                      : '${(w.withdrawMinimumPoints - w.points).clamp(0, 1 << 30)} points to go',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: w.canWithdraw ? AppTheme.accent : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: !w.canWithdraw || wallet.busy
                      ? null
                      : () => _showWithdrawSheet(context, wallet),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: AppTheme.surfaceLight,
                  ),
                  icon: const Icon(Icons.outbox_outlined, size: 20),
                  label: Text('Withdraw (\$${w.pointsValueUsd.toStringAsFixed(2)})'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Withdrawal requests', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          if (wallet.withdrawals.isEmpty)
            const Text('No requests yet', style: TextStyle(color: AppTheme.textSecondary))
          else
            for (final row in wallet.withdrawals)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${row['points']} points · \$${row['amountUsd']}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          Text('${row['method']} · ${Ui.timeAgo(DateTime.tryParse(row['createdAt'] as String? ?? '') ?? DateTime.now())}',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    _statusChip('${row['status']}'),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      );

  Widget _statusChip(String status) {
    final color = switch (status) {
      'paid' || 'approved' => AppTheme.accent,
      'rejected' => AppTheme.danger,
      _ => AppTheme.gold,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
      child: Text(status.toUpperCase(), style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
    );
  }

  void _showWithdrawSheet(BuildContext context, WalletProvider wallet) {
    final method = ValueNotifier('paypal');
    final account = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 18,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Withdraw earnings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Available: ${wallet.wallet.points} points (\$${wallet.wallet.pointsValueUsd.toStringAsFixed(2)})',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ValueListenableBuilder<String>(
              valueListenable: method,
              builder: (_, m, __) => Wrap(
                spacing: 8,
                children: [
                  for (final opt in const ['paypal', 'bank', 'upi', 'crypto'])
                    ChoiceChip(
                      label: Text(opt.toUpperCase()),
                      selected: m == opt,
                      onSelected: (_) => method.value = opt,
                      selectedColor: AppTheme.primary,
                      backgroundColor: AppTheme.surfaceLight,
                      labelStyle: TextStyle(
                        color: m == opt ? Colors.white : AppTheme.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: account,
              decoration: const InputDecoration(hintText: 'Account / email / wallet address'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: wallet.busy
                  ? null
                  : () async {
                      final ok = await wallet.withdraw(
                        points: wallet.wallet.withdrawMinimumPoints,
                        method: method.value,
                        accountDetails: {'account': account.text.trim()},
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!context.mounted) return;
                      Ui.snack(
                        context,
                        ok ? 'Withdrawal requested ✅' : (wallet.error ?? 'Request failed'),
                        error: !ok,
                      );
                    },
              child: const Text('Request withdrawal'),
            ),
          ],
        ),
      ),
    );
  }
}
