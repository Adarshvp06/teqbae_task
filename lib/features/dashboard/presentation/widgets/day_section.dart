import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/split_row.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';
import 'package:teqbae_task/features/attendance/presentation/attendance_controller.dart';
import 'package:teqbae_task/features/attendance/presentation/attendance_failure.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/sync_badge.dart';

import '../../domain/dashboard_data.dart';
import 'info_tile.dart';

/// The chosen day in tiles. Only today has a check-in or check-out button.
class DaySection extends StatelessWidget {
  const DaySection({super.key, required this.data, required this.day});

  final DashboardData data;
  final DayAttendance day;

  @override
  Widget build(BuildContext context) {
    final today = data.today.date;
    final isToday = day.date == today;
    final badge = day.status == AttendanceStatus.notCheckedIn
        ? null
        : SyncBadge(day.hasPending ? SyncStatus.pending : SyncStatus.synced);
    final title = SectionTitle(
      isToday
          ? 'Today Attendance'
          : 'Attendance on ${formatShortDay(day.date)}',
      isLarge: true,
    );
    String time(DateTime? value) =>
        value == null ? '--' : formatTime(data.clock.toCompanyTime(value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge == null) title else SplitRow(text: title, trailing: badge),
        const SizedBox(height: 12),
        TilePair(
          InfoTile(
            tone: TileTone.green,
            icon: Icons.login_rounded,
            value: time(day.checkInAt),
            label: 'Check-in',
          ),
          InfoTile(
            tone: TileTone.red,
            icon: Icons.logout_rounded,
            value: time(day.checkOutAt),
            label: 'Check-out',
          ),
        ),
        const SizedBox(height: 10),
        TilePair(
          InfoTile(
            tone: TileTone.amber,
            icon: Icons.how_to_reg_outlined,
            value: switch (day.status) {
              AttendanceStatus.notCheckedIn =>
                isToday ? 'Not Checked In' : 'No record',
              AttendanceStatus.checkedIn =>
                isToday ? 'Checked In' : 'No check-out',
              AttendanceStatus.checkedOut => 'Checked Out',
            },
            label: 'Status',
          ),
          InfoTile(
            tone: TileTone.pink,
            icon: Icons.calendar_month_outlined,
            value: isToday
                ? 'Today'
                : day.date == today.addDays(-1)
                ? 'Yesterday'
                : formatShortDay(day.date),
            label: 'Date',
            backgroundIcon: Icons.calendar_month_rounded,
          ),
        ),
        const SizedBox(height: 10),
        _TotalTile(
          // A new timer state for each day.
          child: WorkedTime(
            key: ValueKey(day.date),
            day: day,
            clock: data.clock,
          ),
        ),
        if (isToday && day.status != AttendanceStatus.checkedOut) ...[
          const SizedBox(height: 14),
          _ActionButton(
            day.status == AttendanceStatus.notCheckedIn
                ? AttendanceType.checkIn
                : AttendanceType.checkOut,
          ),
        ],
      ],
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const tone = TileTone.blush;
    final foreground = tone.foreground(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.background(context),
        borderRadius: BorderRadius.circular(defaultBorderRadius),
      ),
      child: MergeSemantics(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle.merge(
                style: context.textTheme.headlineLarge?.copyWith(
                  color: foreground,
                  // Stops the running time from jittering.
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                child: child,
              ),
            ),
            gapTiny,
            SizedBox(
              width: double.infinity,
              child: Text(
                'Total In Time',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyLarge?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Counts up every second while checked in. Only this text is rebuilt.
class WorkedTime extends StatefulWidget {
  const WorkedTime({super.key, required this.day, required this.clock});

  final DayAttendance day;
  final CompanyClock clock;

  @override
  State<WorkedTime> createState() => _WorkedTimeState();
}

class _WorkedTimeState extends State<WorkedTime> {
  late final Timer _timer;

  bool get _isRunning => widget.day.status == AttendanceStatus.checkedIn;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = widget.clock;
    final worked = widget.day.workedDuration(
      now: clock.nowUtc,
      today: clock.today,
    );
    return Text(worked == null ? '--' : formatElapsed(worked));
  }
}

class _ActionButton extends ConsumerWidget {
  const _ActionButton(this.type);

  final AttendanceType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBusy = ref.watch(attendanceControllerProvider);
    final label = switch (type) {
      AttendanceType.checkIn => 'Check In',
      AttendanceType.checkOut => 'Check Out',
    };

    final radius = BorderRadius.circular(defaultBorderRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: switch (type) {
          AttendanceType.checkIn => AppColors.checkIn,
          AttendanceType.checkOut => AppColors.checkOut,
        },
        borderRadius: radius,
      ),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.black26,
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(buttonHeight),
          // Keeps the button as large as the colour behind it.
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: context.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: isBusy ? null : () => _record(context, ref),
        child: isBusy
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  gap,
                  Flexible(child: Text('Checking your location…')),
                ],
              )
            : Text(label),
      ),
    );
  }

  Future<void> _record(BuildContext context, WidgetRef ref) async {
    final location = ref.read(locationServiceProvider);
    final failure = await ref
        .read(attendanceControllerProvider.notifier)
        .record(type);
    if (failure == null || !context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(failure.title),
        content: Text(failure.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (failure.action != FailureAction.none)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                failure.action == FailureAction.openAppSettings
                    ? location.openAppSettings()
                    : location.openLocationSettings();
              },
              child: const Text('Open Settings'),
            ),
        ],
      ),
    );
  }
}
