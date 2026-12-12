import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/telephony_service.dart';
import '../../services/wallet_service.dart';

final balanceProvider = FutureProvider.autoDispose<int>(
  (ref) => WalletService().balanceMinor(),
);

String kes(int minor) => 'KES ${(minor / 100).toStringAsFixed(2)}';

class DialerScreen extends ConsumerStatefulWidget {
  const DialerScreen({super.key});

  @override
  ConsumerState<DialerScreen> createState() => _DialerScreenState();
}

class _DialerScreenState extends ConsumerState<DialerScreen> {
  String _number = '';
  Map<String, dynamic>? _quote;
  bool _quoting = false;

  static const _keys = ['1','2','3','4','5','6','7','8','9','*','0','#'];

  void _press(String k) {
    setState(() => _number += k);
    _fetchQuote();
  }

  void _backspace() {
    if (_number.isEmpty) return;
    setState(() => _number = _number.substring(0, _number.length - 1));
    _fetchQuote();
  }

  Future<void> _fetchQuote() async {
    if (_number.length < 10) {
      setState(() => _quote = null);
      return;
    }
    setState(() => _quoting = true);
    try {
      // Normalize local 07... / 01... formats to +254...
      var to = _number;
      if (to.startsWith('0')) to = '+254${to.substring(1)}';
      if (!to.startsWith('+')) to = '+$to';
      final q = await WalletService().quote(to);
      if (mounted) setState(() => _quote = q);
    } catch (_) {
      if (mounted) setState(() => _quote = null);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _call() async {
    if (_number.isEmpty) return;
    var to = _number;
    if (to.startsWith('0')) to = '+254${to.substring(1)}';
    if (!to.startsWith('+')) to = '+$to';
    try {
      final session = await TelephonyService().initiateCall(to);
      if (mounted) {
        context.go('/calls/active', extra: session);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(balanceProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Konvo'),
        actions: [
          IconButton(icon: const Icon(Icons.account_balance_wallet), onPressed: () => context.go('/topup/mpesa')),
          IconButton(icon: const Icon(Icons.history), onPressed: () => context.go('/history')),
          IconButton(icon: const Icon(Icons.person), onPressed: () => context.go('/profile')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Balance', style: Theme.of(context).textTheme.titleMedium),
                balance.when(
                  data: (b) => Text(kes(b), style: Theme.of(context).textTheme.titleLarge),
                  loading: () => const SizedBox(width: 60, child: LinearProgressIndicator()),
                  error: (_, __) => const Text('—'),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                _number.isEmpty ? 'Enter a Kenyan number' : _number,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          if (_quote != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '${kes((_quote!['rate_minor_per_min'] as num).toInt())}/min'
                '${_quoting ? ' …' : ''}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 3,
            childAspectRatio: 1.6,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            children: [
              for (final k in _keys)
                _Key(label: k, onTap: () => _press(k)),
              _Key(label: '⌫', onTap: _backspace),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: FilledButton.icon(
              onPressed: _number.isEmpty ? null : _call,
              icon: const Icon(Icons.call),
              label: const Text('Call'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: Colors.green.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      child: Text(label, style: Theme.of(context).textTheme.headlineSmall),
    );
  }
}
