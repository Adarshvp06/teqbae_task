import 'package:flutter/material.dart';
import 'package:teqbae_task/core/widgets/status_badge.dart';

import '../../domain/attendance_event.dart';

class SyncBadge extends StatelessWidget {
  const SyncBadge(this.status, {super.key, this.isStacked = false});

  final SyncStatus status;
  final bool isStacked;

  @override
  Widget build(BuildContext context) => switch (status) {
    SyncStatus.pending => StatusBadge(
      label: 'Pending Sync',
      icon: Icons.schedule_rounded,
      color: Colors.orange,
      isStacked: isStacked,
    ),
    SyncStatus.synced => StatusBadge(
      label: 'Synced',
      icon: Icons.cloud_done_rounded,
      color: Colors.green,
      isStacked: isStacked,
    ),
    SyncStatus.rejected => StatusBadge(
      label: 'Rejected',
      icon: Icons.cancel_rounded,
      color: Colors.red,
      isStacked: isStacked,
    ),
  };
}
