import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/payments_service.dart';
import '../../theme.dart';

/// Top up via M-Pesa STK Push.
///
/// Flow: enter amount + M-Pesa number → backend triggers STK push → user
/// approves on their handset → we poll status until completed/failed.
class TopUpMpesaScreen extends ConsumerStatefulWidget {
  const TopUpMpesaScreen({super.key});

  @override
  ConsumerState<TopUpMpesaScreen> createState() => _TopUpMpesaScreenState();
}

class _TopUpMpesaScreenState extends ConsumerState<TopUpMpesaScreen> {
  final _amount = TextEditingController(text: '100');
  final _phone = TextEditingController();
  bool _loading = false;
  String? _status;
  bool _success = false;

  static const _presets = [50, 100, 200, 500, 1000];

  @override
  void dispose() {
    _amount.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _status = null;
      _success = false;
    });
    try {
      final amountMinor = (double.parse(_amount.text) * 100).round();
      final topUpId = await PaymentsService().topUpMpesa(
        amountMinor: amountMinor,
        phone: _phone.text.trim(),
      );

      // Poll until the user approves/declines on their phone (max ~2 min).
      for (var i = 0; i < 24; i++) {
        await Future.delayed(const Duration(seconds: 5));
        final status = await PaymentsService().topUpStatus(topUpId);
        if (status == 'completed' || status == 'failed' || status == 'expired') {
          if (mounted) {
            setState(() {
              _success = status == 'completed';
              _status = status == 'completed'
                  ? 'Top-up successful!'
                  : 'Top-up ${status == 'expired' ? 'expired — try again' : 'failed'}';
            });
            ref.invalidate(balanceProvider);
          }
          return;
        }
      }
      if (mounted) {
        setState(() => _status = 'Still pending — check your M-Pesa messages.');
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
      appBar: AppBar(title: const Text('Top up — M-Pesa')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Amount presets
          Text('Amount (KES)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _presets)
                ChoiceChip(
                  label: Text('KES $p'),
                  selected: _amount.text == '$p',
                  onSelected: (_) => setState(() => _amount.text = '$p'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: const InputDecoration(labelText: 'Amount', prefixText: 'KES '),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'M-Pesa phone number',
              hintText: '2547... or 07...',
              prefixIcon: Icon(Icons.phone),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: _loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send),
            label: Text(_loading ? 'Waiting for approval…' : 'Send M-Pesa prompt'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _success ? Icons.check_circle : Icons.info_outline,
                  size: 20,
                  color: _success ? AppColors.callGreen : scheme.primary,
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(_status!, textAlign: TextAlign.center)),
              ],
            ),
          ],
          const SizedBox(height: 32),
          Center(
            child: TextButton.icon(
              onPressed: () => context.push('/topup/card'),
              icon: const Icon(Icons.credit_card, size: 18),
              label: const Text('Pay by card instead'),
            ),
          ),
        ],
      ),
    );
  }
}
