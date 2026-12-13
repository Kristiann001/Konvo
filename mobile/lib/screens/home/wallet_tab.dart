import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/wallet_service.dart';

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

    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Available balance',
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  balance.when(
                    data: (b) => Text(kes(b), style: Theme.of(context).textTheme.displaySmall),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const Text('—'),
                  ),
                  const SizedBox(height: 8),
                  Text('KES — calls to Kenya billed per minute',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.go('/topup/mpesa'),
                  icon: const Icon(Icons.phone_android),
                  label: const Text('Top up — M-Pesa'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/topup/card'),
                  icon: const Icon(Icons.credit_card),
                  label: const Text('Card'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Recent transactions', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          txns.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (e, _) => Text('Failed to load transactions: $e'),
            data: (list) => list.isEmpty
                ? const Text('No transactions yet')
                : Column(
                    children: [
                      for (final t in list.take(20)) _TransactionTile(txn: t as Map<String, dynamic>),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.txn});
  final Map<String, dynamic> txn;

  @override
  Widget build(BuildContext context) {
    final amount = (txn['amount_minor'] as num?)?.toInt() ?? 0;
    final isCredit = amount >= 0;
    return ListTile(
      dense: true,
      leading: Icon(
        isCredit ? Icons.south_west : Icons.north_east,
        color: isCredit ? Colors.green : Colors.red,
      ),
      title: Text(txn['memo'] as String? ?? txn['entry_type'] as String? ?? 'Transaction'),
      subtitle: Text('${txn['created_at'] ?? ''}'),
      trailing: Text(
        '${isCredit ? '+' : ''}${kes(amount)}',
        style: TextStyle(color: isCredit ? Colors.green : Colors.red),
      ),
    );
  }
}
