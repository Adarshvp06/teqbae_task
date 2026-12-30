import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';

import '../../domain/attendance_event.dart';
import '../../domain/day_attendance.dart';
import 'sync_badge.dart';

class DayTile extends StatelessWidget {
  const DayTile({super.key, required this.day, required this.clock});

  final DayAttendance day;
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    String time(DateTime? value) =>
        value == null ? '--' : formatTime(clock.toCompanyTime(value));

    final isToday = day.date == clock.today;
    final worked = isToday && day.checkOutAt == null
        ? 'In progress'
        : switch (day.workedDuration(now: clock.nowUtc, today: clock.today)) {
            final duration? => formatDuration(duration),
            null => 'No check-out',
          };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: padding),
      child: SplitRow(
        text: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isToday ? 'Today' : formatDay(day.date),
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            gapTiny,
            Text(
              '${time(day.checkInAt)} – ${time(day.checkOutAt)}  •  '
              '$worked',
              style: context.textTheme.bodySmall,
            ),
          ],
        ),
        trailing: SyncBadge(
          day.hasPending ? SyncStatus.pending : SyncStatus.synced,
        ),
      ),
    );
  }
}
