import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../../services/telephony_service.dart';
import '../../theme.dart';

final callHistoryProvider = FutureProvider.autoDispose<List<dynamic>>(
  (ref) => TelephonyService().callHistory(),
);

/// Tab 2 — people you spoke to recently.
class RecentsTab extends ConsumerWidget {
  const RecentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(callHistoryProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Recents')),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e')),
        data: (calls) => calls.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.call_missed_outlined, size: 64, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 16),
                    Text('No calls yet', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Your call history will appear here.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(callHistoryProvider),
                child: ListView.separated(
                  itemCount: calls.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                  itemBuilder: (_, i) {
                    final c = calls[i] as Map<String, dynamic>;
                    final billed = (c['billed_minor'] as num?)?.toInt();
                    final seconds = (c['duration_seconds'] as num?)?.toInt();
                    final ended = c['status'] == 'ended';
                    final tint = ended ? AppColors.callGreen : AppColors.callRed;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: tint.withValues(alpha: 0.12),
                        child: Icon(
                          ended ? Icons.call_made : Icons.call_missed,
                          size: 20,
                          color: tint,
                        ),
                      ),
                      title: Text(c['to_number'] as String? ?? ''),
                      subtitle: Text(
                        '${_formatDate(c['created_at'])}'
                        '${seconds != null ? ' • ${(seconds / 60).toStringAsFixed(1)} min' : ''}',
                      ),
                      trailing: billed != null
                          ? Text(
                              kes(billed),
                              style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface),
                            )
                          : null,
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
