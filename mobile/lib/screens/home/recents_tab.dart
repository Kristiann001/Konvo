import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../../services/telephony_service.dart';

final callHistoryProvider = FutureProvider.autoDispose<List<dynamic>>(
  (ref) => TelephonyService().callHistory(),
);

/// Tab 2 — people you spoke to recently.
class RecentsTab extends ConsumerWidget {
  const RecentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(callHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recents')),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e')),
        data: (calls) => calls.isEmpty
            ? const Center(child: Text('No calls yet'))
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(callHistoryProvider),
                child: ListView.separated(
                  itemCount: calls.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final c = calls[i] as Map<String, dynamic>;
                    final billed = (c['billed_minor'] as num?)?.toInt();
                    final seconds = (c['duration_seconds'] as num?)?.toInt();
                    return ListTile(
                      leading: Icon(
                        c['status'] == 'ended' ? Icons.call_made : Icons.call_missed,
                        color: c['status'] == 'ended' ? Colors.green : Colors.grey,
                      ),
                      title: Text(c['to_number'] as String? ?? ''),
                      subtitle: Text(
                        '${_formatDate(c['created_at'])}'
                        '${seconds != null ? ' • ${(seconds / 60).toStringAsFixed(1)} min' : ''}',
                      ),
                      trailing: billed != null ? Text(kes(billed)) : null,
                    );
                  },
                ),
              ),
      ),
    );
  }

  String _formatDate(dynamic iso) {
    if (iso is! String) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    final local = dt.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
