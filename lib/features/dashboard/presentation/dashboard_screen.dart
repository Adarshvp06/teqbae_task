import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';

import '../domain/dashboard_data.dart';
import 'widgets/activity_list.dart';
import 'widgets/dashboard_view.dart';
import 'widgets/day_section.dart';
import 'widgets/employee_header.dart';
import 'widgets/info_tile.dart';
import 'widgets/sync_card.dart';
import 'widgets/week_strip.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// Null means today, so that the page moves on at midnight.
  CalendarDate? _selected;

  CalendarDate _dateFor(DashboardData data) {
    final selected = _selected;
    // A new month moves the earliest date, perhaps past the chosen day.
    return selected == null || selected.isBefore(data.earliestDate)
        ? data.today.date
        : selected;
  }

  @override
  Widget build(BuildContext context) => DashboardView(
    title: 'Dashboard',
    header: (data) => Center(
      heightFactor: 1,
      child: ConstrainedBox(
        // The same width as the page below.
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            paddingLarge,
            padding,
            paddingLarge,
            padding,
          ),
          child: Column(
            children: [
              EmployeeHeader(data.workspace.employee),
              const SizedBox(height: 12),
              WeekStrip(
                today: data.today.date,
                earliest: data.earliestDate,
                selected: _dateFor(data),
                onSelected: (date) => setState(
                  () => _selected = date == data.today.date ? null : date,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    builder: (data) => [
      DaySection(data: data, day: data.dayFor(_dateFor(data))),
      SyncCard(data),
      _LeaveSection(data.balance),
      _ActivitySection(data),
    ],
  );
}

class _LeaveSection extends StatelessWidget {
  const _LeaveSection(this.balance);

  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      gapSmall,
      const SectionTitle('Leave Balance', isLarge: true),
      const SizedBox(height: 12),
      TilePair(
        InfoTile(
          tone: TileTone.blush,
          icon: Icons.luggage_outlined,
          value: formatDays(balance.availableFor(LeaveType.casual)),
          label: 'Casual',
        ),
        InfoTile(
          tone: TileTone.amber,
          icon: Icons.medical_services_outlined,
          value: formatDays(balance.availableFor(LeaveType.sick)),
          label: 'Sick',
        ),
      ),
    ],
  );
}

class _ActivitySection extends StatelessWidget {
  const _ActivitySection(this.data);

  final DashboardData data;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SplitRow(
        text: const SectionTitle('Your Attendance', isLarge: true),
        trailing: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: context.textMuted,
            padding: EdgeInsets.zero,
          ),
          onPressed: () => context.goNamed(RouteNames.attendance),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_right_alt_rounded),
          label: const Text('View ALL'),
        ),
      ),
      if (data.recentDays.isEmpty)
        Text(
          'No attendance yet. Your first check-in will appear here.',
          style: context.textTheme.bodyMedium,
        )
      else
        ActivityList(days: data.recentDays, clock: data.clock),
    ],
  );
}
