import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/detail_card.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';

import '../../domain/attendance_event.dart';
import '../../domain/day_attendance.dart';
import 'calendar_icon.dart';
import 'sync_badge.dart';

class DayCard extends StatelessWidget {
  const DayCard({super.key, required this.day, required this.clock});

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

    final details = [
      Detail(
        icon: Icons.login_rounded,
        color: Colors.green,
        label: 'CHECK IN',
        child: Text(time(day.checkInAt)),
      ),
      Detail(
        icon: Icons.logout_rounded,
        color: Colors.red,
        label: 'CHECK OUT',
        child: Text(time(day.checkOutAt)),
      ),
      Detail(
        icon: Icons.timelapse_rounded,
        color: Colors.pink,
        label: 'WORKED',
        child: Text(worked),
      ),
    ];

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SplitRow(
            text: Row(
              children: [
                // The date is written out next to it.
                ExcludeSemantics(child: CalendarIcon(day.date)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isToday ? 'Today' : formatDay(day.date),
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            trailing: SyncBadge(
              day.hasPending ? SyncStatus.pending : SyncStatus.synced,
            ),
          ),
          const SizedBox(height: 12),
          DetailPanel(
            child: context.hasLargeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: paddingLarge,
                    children: details,
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: padding,
                    children: [
                      for (final detail in details) Expanded(child: detail),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
