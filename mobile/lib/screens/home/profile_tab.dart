import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';

/// Tab 4 — profile: account info, top-up shortcuts, logout.
class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(balanceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: const Text('Account'),
            subtitle: balance.when(
              data: (b) => Text('Balance: ${kes(b)}'),
              loading: () => const Text('Balance: …'),
              error: (_, __) => const Text('Balance: —'),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet),
            title: const Text('Top up'),
            subtitle: const Text('M-Pesa or card'),
            onTap: () => context.go('/topup/mpesa'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long),
            title: const Text('Transactions'),
            subtitle: const Text('View in Wallet tab'),
            onTap: () {}, // Wallet tab holds transactions
          ),
          ListTile(
            leading: const Icon(Icons.support_agent),
            title: const Text('Help & support'),
            onTap: () {}, // TODO: support channel
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Log out', style: TextStyle(color: Colors.red)),
            onTap: () async {
              await AuthService().logout();
              await ApiClient.instance.clearTokens();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }
}
