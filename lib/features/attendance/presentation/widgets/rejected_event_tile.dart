import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';

import '../../domain/attendance_event.dart';
import '../attendance_failure.dart';
import 'sync_badge.dart';

class RejectedEventTile extends StatelessWidget {
  const RejectedEventTile({
    super.key,
    required this.event,
    required this.clock,
  });

  final AttendanceEvent event;
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    final name = switch (event.type) {
      AttendanceType.checkIn => 'Check-in',
      AttendanceType.checkOut => 'Check-out',
    };
    final time = formatDateTime(clock.toCompanyTime(event.occurredAt));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: padding),
      child: SplitRow(
        text: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$name, $time',
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            gapTiny,
            Text(rejectionReason(event), style: context.textTheme.bodySmall),
          ],
        ),
        trailing: SyncBadge(event.status),
      ),
    );
  }
}
