import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../providers.dart';
import '../../services/telephony_service.dart';
import '../../theme.dart';

/// In-call screen — timer, rate, end call.
///
/// The audio path lives in the telephony plugin (TBD once the minutes
/// provider is chosen). This screen tracks elapsed time; billing is
/// finalized server-side from the provider CDR.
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

  String get _timerLabel {
    final m = _elapsed.inMinutes.toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _hangUp() async {
    final id = _session?['id'] as String?;
    if (id != null) {
      try {
        await TelephonyService().endCall(id);
      } catch (_) {
        // Provider CDR is authoritative for billing anyway.
      }
    }
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rate = (_session?['rate_snapshot_minor'] as num?)?.toInt() ?? 0;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            // Caller info + timer
            const Icon(Icons.call, size: 56, color: AppColors.callGreen),
            const SizedBox(height: 24),
            Text(_to, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(
              _timerLabel,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w300,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${kes(rate)}/min',
                style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
              ),
            ),
            const Spacer(),

            // Call controls — wire to telephony plugin once provider chosen
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CallButton(icon: Icons.mic_off_outlined, label: 'Mute', onTap: () {}),
                _CallButton(icon: Icons.volume_up_outlined, label: 'Speaker', onTap: () {}),
                _CallButton(icon: Icons.dialpad, label: 'Keypad', onTap: () {}),
              ],
            ),
            const SizedBox(height: 48),

            // End call
            SizedBox(
              width: 72,
              height: 72,
              child: Material(
                color: AppColors.callRed,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _hangUp,
                  child: const Icon(Icons.call_end, color: Colors.white, size: 32),
                ),
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: scheme.surfaceContainer,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 60,
              height: 60,
              child: Icon(icon, size: 26, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
      ],
    );
  }
}
