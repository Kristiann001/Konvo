import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../services/payments_service.dart';

/// Top up via bank card — hosted PSP checkout.
/// TODO: open the returned checkout_url in a webview/browser once the PSP
/// is chosen (see backend apps/payments/card.py).
class TopUpCardScreen extends StatefulWidget {
  const TopUpCardScreen({super.key});

  @override
  State<TopUpCardScreen> createState() => _TopUpCardScreenState();
}

class _TopUpCardScreenState extends State<TopUpCardScreen> {
  final _amount = TextEditingController(text: '100');
  bool _loading = false;
  String? _status;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final amountMinor = (double.parse(_amount.text) * 100).round();
      final result = await PaymentsService().topUpCard(amountMinor: amountMinor);
      if (mounted) {
        setState(() => _status = 'Checkout: $result\n(Complete payment, then return here.)');
      }
    } catch (e) {
      if (mounted) setState(() => _status = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Top up — Card')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.credit_card, size: 48, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Secure card payment',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Visa, Mastercard and more — handled by our payment partner.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: const InputDecoration(labelText: 'Amount', prefixText: 'KES '),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: _loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.lock_outline),
            label: const Text('Continue to payment'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 20),
            Text(_status!, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
          Center(
            child: TextButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.phone_android, size: 18),
              label: const Text('Use M-Pesa instead'),
            ),
          ),
        ],
      ),
    );
  }
}
