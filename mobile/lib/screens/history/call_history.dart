import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/telephony_service.dart';
import '../home/dialer.dart' show kes;

final callHistoryProvider = FutureProvider.autoDispose<List<dynamic>>(
  (ref) => TelephonyService().callHistory(),
);

class CallHistoryScreen extends ConsumerWidget {
  const CallHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(callHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Call history')),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e')),
        data: (calls) => calls.isEmpty
            ? const Center(child: Text('No calls yet'))
            : ListView.separated(
                itemCount: calls.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final c = calls[i] as Map<String, dynamic>;
                  final billed = (c['billed_minor'] as num?)?.toInt();
                  return ListTile(
                    leading: Icon(
                      c['status'] == 'ended' ? Icons.call_made : Icons.call_missed,
                      color: c['status'] == 'ended' ? Colors.green : Colors.grey,
                    ),
                    title: Text(c['to_number'] as String? ?? ''),
                    subtitle: Text(
                      '${c['created_at'] ?? ''}'
                      '${c['duration_seconds'] != null ? ' • ${((c['duration_seconds'] as num) / 60).toStringAsFixed(1)} min' : ''}',
                    ),
                    trailing: billed != null ? Text(kes(billed)) : null,
                  );
                },
              ),
      ),
    );
  }
}
