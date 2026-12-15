import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/wallet_service.dart';
import '../../theme.dart';

final transactionsProvider = FutureProvider.autoDispose<List<dynamic>>(
  (ref) => WalletService().transactions(),
);

/// Tab 3 — wallet balance, top-up entry points, recent transactions.
class WalletTab extends ConsumerWidget {
  const WalletTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(balanceProvider);
    final txns = ref.watch(transactionsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(balanceProvider);
          ref.invalidate(transactionsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Balance card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.account_balance_wallet_outlined, color: scheme.primary),
                        const SizedBox(width: 8),
                        Text('Available balance',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                    const SizedBox(height: 12),
                    balance.when(
                      data: (b) => Text(
                        kes(b),
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                      ),
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const Text('—'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Calls to Kenya are billed per minute',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Top-up actions
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/topup/mpesa'),
                    icon: const Icon(Icons.phone_android),
                    label: const Text('M-Pesa'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/topup/card'),
                    icon: const Icon(Icons.credit_card),
                    label: const Text('Card'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // Transactions
            Text('Recent transactions', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            txns.when(
              loading: () => const Center(
                child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Failed to load transactions: $e'),
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No transactions yet — top up to start calling.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : Card(
                      child: Column(
                        children: [
                          for (final t in list.take(20))
                            _TransactionTile(txn: t as Map<String, dynamic>),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.txn});
  final Map<String, dynamic> txn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final amount = (txn['amount_minor'] as num?)?.toInt() ?? 0;
    final isCredit = amount >= 0;
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: (isCredit ? AppColors.callGreen : AppColors.callRed).withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isCredit ? Icons.south_west : Icons.north_east,
          size: 18,
          color: isCredit ? AppColors.callGreen : AppColors.callRed,
        ),
      ),
      title: Text(
        txn['memo'] as String? ?? txn['entry_type'] as String? ?? 'Transaction',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(_formatDate(txn['created_at'])),
      trailing: Text(
        '${isCredit ? '+' : ''}${kes(amount)}',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: isCredit ? AppColors.callGreen : scheme.error,
        ),
      ),
    );
  }

  String _formatDate(dynamic iso) {
    if (iso is! String) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    final local = dt.toLocal();
    return '${local.day}/${local.month}/${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
