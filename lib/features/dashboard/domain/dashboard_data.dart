import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';

import 'workspace.dart';

/// Everything on the dashboard, read from the phone's database.
class DashboardData {
  const DashboardData({
    required this.workspace,
    required this.clock,
    required this.today,
    required this.balance,
    required this.history,
    required this.pendingEvents,
    required this.rejectedEvents,
    required this.updatedAt,
    this.refreshError,
  });

  static const recentCount = 5;

  final Workspace workspace;
  final CompanyClock clock;
  final DayAttendance today;
  final LeaveBalance balance;

  /// Newest first.
  final List<DayAttendance> history;
  final List<AttendanceEvent> pendingEvents;

  /// Newest first.
  final List<AttendanceEvent> rejectedEvents;

  /// When the server data was last fully downloaded.
  final DateTime updatedAt;

  /// Why the latest download failed, if it did. The data shown is then older.
  final CustomException? refreshError;

  List<DayAttendance> get recentDays => history.take(recentCount).toList();

  /// [history] covers this month and last month, so nothing is known about
  /// days before this one.
  CalendarDate get earliestDate =>
      CalendarDate(today.date.year, today.date.month - 1, 1);

  /// The days with attendance in the month of [date], newest first.
  List<DayAttendance> daysInMonth(CalendarDate date) => [
    for (final day in history)
      if (day.date.monthKey == date.monthKey) day,
  ];

  /// The attendance of one day, empty if there was none.
  DayAttendance dayFor(CalendarDate date) => date == today.date
      ? today
      : history.where((day) => day.date == date).firstOrNull ??
            DayAttendance.merge(date: date);

  /// Explains why today's status may differ from what the employee tapped.
  List<AttendanceEvent> get rejectedToday => [
    for (final event in rejectedEvents)
      if (event.companyDate == today.date) event,
  ];
}
