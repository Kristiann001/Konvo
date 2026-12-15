import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/contacts_service.dart';
import '../../services/telephony_service.dart';
import '../../services/wallet_service.dart';
import '../../theme.dart';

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

  static const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

  void _press(String k) {
    setState(() => _number += k);
    _fetchQuote();
  }

  void _backspace() {
    if (_number.isEmpty) return;
    setState(() => _number = _number.substring(0, _number.length - 1));
    _fetchQuote();
  }

  /// Normalize user input (07..., 254..., +254..., or raw digits) to E.164.
  String? _toE164(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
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
      final quote = await WalletService().quote(to);
      if (mounted) setState(() => _quote = quote);
    } catch (_) {
      if (mounted) setState(() => _quote = null);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _call(String toE164) async {
    try {
      final session = await TelephonyService().initiateCall(toE164);
      if (mounted) context.push('/calls/active', extra: session);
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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Konvo'),
        actions: [
          balance.maybeWhen(
            data: (b) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    kes(b),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
            orElse: () => const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<_KeypadView>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _KeypadView.keypad, icon: Icon(Icons.dialpad), label: Text('Keypad')),
                ButtonSegment(value: _KeypadView.contacts, icon: Icon(Icons.contacts), label: Text('Contacts')),
              ],
              selected: {_view},
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
          ),
          Expanded(
            child: _view == _KeypadView.keypad ? _buildKeypad(scheme) : _ContactsView(onCall: _call),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypad(ColorScheme scheme) {
    final canCall = _toE164(_number) != null;
    return Column(
      children: [
        // Number display + rate quote
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _number.isEmpty ? 'Enter a Kenyan number' : _number,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: _number.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
                          ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (_quote != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.speed, size: 16, color: scheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      '${kes((_quote!['rate_minor_per_min'] as num).toInt())}/min'
                      '${_quoting ? ' …' : ''}',
                      style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                    ),
                  ],
                )
              else if (_quoting)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Dial pad — circular keys
        Expanded(
          child: GridView.count(
            crossAxisCount: 3,
            childAspectRatio: 1.1,
            padding: const EdgeInsets.symmetric(horizontal: 40),
            children: [
              for (final k in _keys) _DialKey(label: k, onTap: () => _press(k)),
              _DialKey(
                label: 'backspace',
                icon: Icons.backspace_outlined,
                onTap: _backspace,
              ),
            ],
          ),
        ),

        // Call button
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: SizedBox(
            width: double.infinity,
            height: 60,
            child: FilledButton.icon(
              onPressed: canCall ? () => _call(_toE164(_number)!) : null,
              icon: const Icon(Icons.call),
              label: const Text('Call', style: TextStyle(fontSize: 18)),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.callGreen,
                disabledBackgroundColor: scheme.surfaceContainerHighest,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Circular dial-pad key.
class _DialKey extends StatelessWidget {
  const _DialKey({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Material(
        color: scheme.surfaceContainer,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 68,
            height: 68,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 26, color: scheme.onSurfaceVariant)
                  : Text(
                      label!,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contacts sub-view inside the Keypad tab.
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
          final scheme = Theme.of(context).colorScheme;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.contacts_outlined, size: 64, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text(
                    'No phone contacts found',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Grant contacts permission to see people you can call.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.separated(
          itemCount: contacts.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
          itemBuilder: (_, i) {
            final c = contacts[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Text(
                  c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                  style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer),
                ),
              ),
              title: Text(c.name),
              subtitle: Text(c.e164),
              trailing: IconButton.filledTonal(
                icon: const Icon(Icons.call, color: AppColors.callGreen, size: 20),
                onPressed: () => widget.onCall(c.e164),
              ),
            );
          },
        );
      },
    );
  }
}
