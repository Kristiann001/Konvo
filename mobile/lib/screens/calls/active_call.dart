import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/telephony_service.dart';
import '../home/dialer.dart' show kes;

/// In-call screen. The media path itself lives in the telephony plugin —
/// this screen tracks elapsed time and shows balance info passed from the
/// dialer. Wire mute/speaker/hold once the provider plugin is chosen.
class ActiveCallScreen extends StatefulWidget {
  const ActiveCallScreen({super.key});

  @override
  State<ActiveCallScreen> createState() => _ActiveCallScreenState();
}

class _ActiveCallScreenState extends State<ActiveCallScreen> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  Map<String, dynamic>? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session ??= GoRouterState.of(context).extra as Map<String, dynamic>?;
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _to => (_session?['to_number'] as String?) ?? '';

  Future<void> _hangUp() async {
    final id = _session?['id'] as String?;
    if (id != null) {
      try {
        await TelephonyService().endCall(id);
      } catch (_) {/* provider CDR is authoritative anyway */}
    }
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final rate = (_session?['rate_snapshot_minor'] as num?)?.toInt() ?? 0;
    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 48),
            Column(
              children: [
                Text(_to, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  '${_elapsed.inMinutes.toString().padLeft(2, '0')}:${(_elapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 8),
                Text('${kes(rate)}/min', style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
            Column(
              children: [
                // TODO: mute / speaker / hold buttons once telephony plugin chosen
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.mic_off),
                      onPressed: () {},
                    ),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.volume_up),
                      onPressed: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                FilledButton.icon(
                  onPressed: _hangUp,
                  icon: const Icon(Icons.call_end),
                  label: const Text('End call'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    minimumSize: const Size(180, 56),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
