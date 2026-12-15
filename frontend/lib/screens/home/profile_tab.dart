import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';

/// Tab 4 — profile: account info, shortcuts, logout.
class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(balanceProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        children: [
          // Account header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.person, size: 32, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Konvo user', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      balance.when(
                        data: (b) => Text(
                          'Balance: ${kes(b)}',
                          style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                        ),
                        loading: () => const Text('Balance: …'),
                        error: (_, __) => const Text('Balance: —'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _Section(
            children: [
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Top up wallet'),
                subtitle: const Text('M-Pesa or card'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/topup/mpesa'),
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('Transactions'),
                subtitle: const Text('View in Wallet tab'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {},
              ),
              ListTile(
                leading: const Icon(Icons.support_agent_outlined),
                title: const Text('Help & support'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {}, // TODO: support channel
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            children: [
              ListTile(
                leading: Icon(Icons.logout, color: scheme.error),
                title: Text('Log out', style: TextStyle(color: scheme.error)),
                onTap: () async {
                  await AuthService().logout();
                  await ApiClient.instance.clearTokens();
                  if (context.mounted) context.go('/login');
                },
              ),
            ],
          ),
          const SizedBox(height: 32),
          Center(
            child: Text(
              'Konvo · Calls to Kenya',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: children),
    );
  }
}
