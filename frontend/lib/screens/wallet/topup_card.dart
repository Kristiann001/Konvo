import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../services/payments_service.dart';

class TopUpCardScreen extends StatefulWidget {
  const TopUpCardScreen({super.key});

  @override
  State<TopUpCardScreen> createState() => _TopUpCardScreenState();
}

class _TopUpCardScreenState extends State<TopUpCardScreen> {
  final _amount = TextEditingController(text: '100');
  bool _loading = false;
  String? _status;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final amountMinor = (double.parse(_amount.text) * 100).round();
      final result = await PaymentsService().topUpCard(amountMinor: amountMinor);
      if (mounted) {
        setState(() => _status = 'Checkout: $result\n(Complete payment in browser/webview, then return here.)');
      }
    } catch (e) {
      if (mounted) setState(() => _status = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Top up with card')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: const InputDecoration(labelText: 'Amount (KES)', prefixText: 'KES '),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Continue to card payment'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 16),
            Text(_status!, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
          TextButton(
            onPressed: () => context.go('/topup/mpesa'),
            child: const Text('Use M-Pesa instead'),
          ),
        ],
      ),
    );
  }
}
