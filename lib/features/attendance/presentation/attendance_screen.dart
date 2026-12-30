import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/back_to_dashboard_button.dart';
import 'package:teqbae_task/core/widgets/detail_card.dart';
import 'package:teqbae_task/core/widgets/no_item_found.dart';
import 'package:teqbae_task/features/dashboard/domain/dashboard_data.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/dashboard_view.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/info_tile.dart';

import '../domain/day_attendance.dart';
import 'widgets/day_card.dart';
import 'widgets/month_switch.dart';
import 'widgets/rejected_event_tile.dart';

/// This month or last month, plus events the server refused.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _showsLastMonth = false;

  @override
  Widget build(BuildContext context) => DashboardView(
    title: 'Attendance',
    leading: const BackToDashboardButton(),
    builder: (data) {
      final thisMonth = data.today.date;
      final lastMonth = data.earliestDate;
      final month = _showsLastMonth ? lastMonth : thisMonth;
      final days = data.daysInMonth(month);

      return [
        if (data.rejectedEvents.isNotEmpty) _RejectedCard(data),
        MonthSwitch(
          months: [lastMonth, thisMonth],
          selected: month,
          onSelected: (month) =>
              setState(() => _showsLastMonth = month == lastMonth),
        ),
        if (days.isEmpty)
          NoItemFound(
            icon: Icons.event_busy_rounded,
            title: 'No attendance in ${formatMonth(month)}',
            message: 'Your check-ins and check-outs will appear here.',
          )
        else ...[
          _Summary(days),
          for (final day in days)
            DayCard(key: ValueKey(day.date), day: day, clock: data.clock),
        ],
      ];
    },
  );
}

class _Summary extends StatelessWidget {
  const _Summary(this.days);

  final List<DayAttendance> days;

  @override
  Widget build(BuildContext context) => TilePair(
    InfoTile(
      tone: TileTone.green,
      icon: Icons.event_available_rounded,
      value: formatDays(days.length),
      label: 'Present',
    ),
    InfoTile(
      tone: TileTone.amber,
      icon: Icons.timelapse_rounded,
      value: formatDuration(totalWorked(days)),
      label: 'Total worked',
    ),
  );
}

class _RejectedCard extends StatelessWidget {
  const _RejectedCard(this.data);

  final DashboardData data;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Rejected by the server'),
        gapSmall,
        for (final event in data.rejectedEvents)
          RejectedEventTile(event: event, clock: data.clock),
      ],
    ),
  );
}
