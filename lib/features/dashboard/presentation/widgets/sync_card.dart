import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/rejected_event_tile.dart';

import '../../domain/dashboard_data.dart';

class SyncCard extends ConsumerWidget {
  const SyncCard(this.data, {super.key});

  final DashboardData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    final pending = data.pendingEvents.length;
    final error = sync.lastResult?.error;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SplitRow(
            text: Text(switch (pending) {
              0 => 'All attendance is synced',
              1 => '1 event waiting to sync',
              _ => '$pending events waiting to sync',
            }, style: context.textTheme.bodyMedium),
            trailing: OutlinedButton.icon(
              onPressed: sync.isSyncing
                  ? null
                  : ref.read(syncControllerProvider.notifier).syncNow,
              icon: sync.isSyncing
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 18),
              label: Text(sync.isSyncing ? 'Syncing…' : 'Sync Now'),
            ),
          ),
          if (pending > 0 &&
              !sync.isSyncing &&
              (error != null || !sync.hasNetwork)) ...[
            gapSmall,
            Text(
              sync.hasNetwork
                  ? '${error!.message} Your attendance is saved on this phone '
                        'and will be sent automatically.'
                  : 'Saved on this phone. It will be sent when you are back '
                        'online.',
              style: context.textTheme.bodySmall,
            ),
          ],
          for (final event in data.rejectedToday)
            RejectedEventTile(event: event, clock: data.clock),
        ],
      ),
    );
  }
}
