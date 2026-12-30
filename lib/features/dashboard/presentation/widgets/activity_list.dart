import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/calendar_icon.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/day_tile.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/sync_badge.dart';

import 'info_tile.dart';

/// Days under the headings Today, Yesterday and then each month.
class ActivityList extends StatelessWidget {
  const ActivityList({super.key, required this.days, required this.clock});

  /// Newest first.
  final List<DayAttendance> days;
  final CompanyClock clock;

  String _heading(CalendarDate date) => switch (date.daysUntil(clock.today)) {
    0 => 'Today',
    1 => 'Yesterday',
    _ => formatMonth(date),
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (index, day) in days.indexed) ...[
          if (index == 0 ||
              _heading(days[index - 1].date) != _heading(day.date))
            _Heading(_heading(day.date)),
          // The columns do not fit large text, so use the wrapping layout.
          if (context.hasLargeText)
            DayTile(day: day, clock: clock)
          else
            _ActivityRow(day: day, clock: clock),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: padding),
    child: Row(
      children: [
        Expanded(child: Divider(color: context.borderColor)),
        gap,
        Text(
          text,
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        gap,
        Expanded(child: Divider(color: context.borderColor)),
      ],
    ),
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.day, required this.clock});

  final DayAttendance day;
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    String time(DateTime? value) =>
        value == null ? '--' : formatTime(clock.toCompanyTime(value));

    final isInProgress = day.date == clock.today && day.checkOutAt == null;
    final worked = day.workedDuration(now: clock.nowUtc, today: clock.today);

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(defaultBorderRadius),
          child: SizedBox(
            // The same for every row. Fits a badge of two lines.
            height: MediaQuery.textScalerOf(context).scale(46) + 16,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                _Box(child: CalendarIcon(day.date)),
                Expanded(
                  flex: 5,
                  child: _Box(
                    right: 14,
                    child: _Cell('CHECK IN', time(day.checkInAt)),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Stack(
                    clipBehavior: Clip.none,
                    fit: StackFit.passthrough,
                    children: [
                      _Box(
                        left: 14,
                        child: _Cell('CHECK OUT', time(day.checkOutAt)),
                      ),
                      const Positioned(
                        // Half over the check-in box.
                        left: -13,
                        top: 0,
                        bottom: 0,
                        child: _Arrow(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: _Box(
                    child: _Cell(
                      'HOURS SPENT',
                      isInProgress
                          ? 'In progress'
                          : worked == null
                          ? '--'
                          : formatElapsed(worked),
                    ),
                  ),
                ),
                _Box(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 44,
                      child: SyncBadge(
                        day.hasPending ? SyncStatus.pending : SyncStatus.synced,
                        isStacked: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.left = 6, this.right = 6});

  final Widget child;
  final double left;
  final double right;

  @override
  Widget build(BuildContext context) => Container(
    color: TileTone.blush.background(context),
    padding: EdgeInsets.fromLTRB(left, padding, right, padding),
    alignment: Alignment.center,
    child: child,
  );
}

class _Arrow extends StatelessWidget {
  const _Arrow();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: context.theme.scaffoldBackgroundColor,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.arrow_forward_rounded, size: 14),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        children: [
          Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(
              fontSize: 10,
              color: context.textMuted,
            ),
          ),
          gapTiny,
          Text(
            value,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.theme.brightness == Brightness.light
                  ? Colors.green.shade800
                  : Colors.green.shade300,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
