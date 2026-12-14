import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/contacts_service.dart';
import '../../services/telephony_service.dart';
import '../../services/wallet_service.dart';

enum _KeypadView { keypad, contacts }

/// Tab 1 — dial pad with live rate quote + saved phone contacts.
class KeypadTab extends ConsumerStatefulWidget {
  const KeypadTab({super.key});

  @override
  ConsumerState<KeypadTab> createState() => _KeypadTabState();
}

class _KeypadTabState extends ConsumerState<KeypadTab> {
  _KeypadView _view = _KeypadView.keypad;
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

  /// Normalize what the user typed into E.164.
  String? _toE164(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return null;
    if (raw.trim().startsWith('+')) return '+$digits';
    if (digits.startsWith('0') && digits.length == 10) return '+254${digits.substring(1)}';
    if (digits.startsWith('254')) return '+$digits';
    if (digits.length >= 9) return '+$digits';
    return null;
  }

  Future<void> _fetchQuote() async {
    final to = _toE164(_number);
    if (to == null || _number.length < 9) {
      setState(() => _quote = null);
      return;
    }
    setState(() => _quoting = true);
    try {
      final q = await WalletService().quote(to);
      if (mounted) setState(() => _quote = q);
    } catch (_) {
      if (mounted) setState(() => _quote = null);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _call(String toE164) async {
    try {
      final session = await TelephonyService().initiateCall(toE164);
      if (mounted) context.go('/calls/active', extra: session);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _callTyped() async {
    final to = _toE164(_number);
    if (to == null) return;
    await _call(to);
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(balanceProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Konvo'),
        actions: [
          balance.when(
            data: (b) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text(kes(b), style: const TextStyle(fontWeight: FontWeight.bold))),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<_KeypadView>(
              segments: const [
                ButtonSegment(value: _KeypadView.keypad, icon: Icon(Icons.dialpad), label: Text('Keypad')),
                ButtonSegment(value: _KeypadView.contacts, icon: Icon(Icons.contacts), label: Text('Contacts')),
              ],
              selected: {_view},
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
          ),
          Expanded(
            child: _view == _KeypadView.keypad ? _buildKeypad() : _ContactsView(onCall: _call),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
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
            for (final k in _keys) _Key(label: k, onTap: () => _press(k)),
            _Key(label: '⌫', onTap: _backspace),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: FilledButton.icon(
            onPressed: _toE164(_number) == null ? null : _callTyped,
            icon: const Icon(Icons.call),
            label: const Text('Call'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: Colors.green.shade700,
            ),
          ),
        ),
      ],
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

class _ContactsView extends StatefulWidget {
  const _ContactsView({required this.onCall});
  final Future<void> Function(String e164) onCall;

  @override
  State<_ContactsView> createState() => _ContactsViewState();
}

class _ContactsViewState extends State<_ContactsView> {
  late final Future<List<DialableContact>> _future;

  @override
  void initState() {
    super.initState();
    _future = ContactsService().fetchDialable();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DialableContact>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Could not load contacts: ${snap.error}'));
        }
        final contacts = snap.data ?? [];
        if (contacts.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No phone contacts found.\nGrant contacts permission to see people you can call.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          itemCount: contacts.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final c = contacts[i];
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(c.name),
              subtitle: Text(c.e164),
              trailing: IconButton(
                icon: const Icon(Icons.call, color: Colors.green),
                onPressed: () => widget.onCall(c.e164),
              ),
            );
          },
        );
      },
    );
  }
}
