import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/payments_service.dart';
import '../home/dialer.dart' show balanceProvider;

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

  static const _presets = [50, 100, 200, 500, 1000];

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final amountMinor = (double.parse(_amount.text) * 100).round();
      final topUpId = await PaymentsService().topUpMpesa(
        amountMinor: amountMinor,
        phone: _phone.text.trim(),
      );
      // Poll status — STK approval happens on the user's handset.
      for (var i = 0; i < 24; i++) {
        await Future.delayed(const Duration(seconds: 5));
        final status = await PaymentsService().topUpStatus(topUpId);
        if (status == 'completed' || status == 'failed' || status == 'expired') {
          if (mounted) {
            setState(() => _status = status == 'completed' ? 'Top-up successful!' : 'Top-up $status');
            ref.invalidate(balanceProvider);
          }
          return;
        }
      }
      if (mounted) setState(() => _status = 'Still pending — check your M-Pesa messages.');
    } catch (e) {
      if (mounted) setState(() => _status = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Top up with M-Pesa')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            spacing: 8,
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
            decoration: const InputDecoration(labelText: 'Amount (KES)', prefixText: 'KES '),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'M-Pesa phone number',
              hintText: '2547... or 07...',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Send M-Pesa prompt'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 16),
            Text(_status!, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
          TextButton(
            onPressed: () => context.go('/topup/card'),
            child: const Text('Pay by card instead'),
          ),
        ],
      ),
    );
  }
}
