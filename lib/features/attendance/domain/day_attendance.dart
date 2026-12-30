import 'package:teqbae_task/core/time/calendar_date.dart';

import 'attendance_event.dart';
import 'attendance_record.dart';

enum AttendanceStatus { notCheckedIn, checkedIn, checkedOut }

/// What the employee sees for one day: the server's record plus any events
/// still waiting to be sent.
class DayAttendance {
  const DayAttendance._({
    required this.date,
    this.checkInAt,
    this.checkOutAt,
    this.isCheckInPending = false,
    this.isCheckOutPending = false,
  });

  /// The server's times win. Pending events only fill the gaps, and synced or
  /// rejected events are ignored: a synced one is already in [record], and a
  /// rejected one never counted.
  factory DayAttendance.merge({
    required CalendarDate date,
    AttendanceRecord? record,
    Iterable<AttendanceEvent> events = const [],
  }) {
    DateTime? pendingTime(AttendanceType type) => events
        .where(
          (e) =>
              e.status == SyncStatus.pending &&
              e.companyDate == date &&
              e.type == type,
        )
        .firstOrNull
        ?.occurredAt;

    final pendingCheckIn = pendingTime(AttendanceType.checkIn);
    final pendingCheckOut = pendingTime(AttendanceType.checkOut);
    return DayAttendance._(
      date: date,
      checkInAt: record?.checkInAt ?? pendingCheckIn,
      checkOutAt: record?.checkOutAt ?? pendingCheckOut,
      isCheckInPending: record == null && pendingCheckIn != null,
      isCheckOutPending: record?.checkOutAt == null && pendingCheckOut != null,
    );
  }

  final CalendarDate date;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final bool isCheckInPending;
  final bool isCheckOutPending;

  bool get hasPending => isCheckInPending || isCheckOutPending;

  AttendanceStatus get status {
    if (checkOutAt != null) return AttendanceStatus.checkedOut;
    if (checkInAt != null) return AttendanceStatus.checkedIn;
    return AttendanceStatus.notCheckedIn;
  }

  /// Time worked so far, or in total once checked out. Null when there is no
  /// check-in, or when an earlier day was never checked out.
  Duration? workedDuration({
    required DateTime now,
    required CalendarDate today,
  }) {
    final start = checkInAt;
    if (start == null) return null;
    final end = checkOutAt ?? (date == today ? now : null);
    if (end == null) return null;
    final worked = end.difference(start);
    // The phone's clock can be behind the server's recorded time.
    return worked.isNegative ? Duration.zero : worked;
  }
}

/// The time worked on all finished days. A day without a check-out is left
/// out, so the total does not depend on the current time.
Duration totalWorked(Iterable<DayAttendance> days) {
  var total = Duration.zero;
  for (final day in days) {
    if (day.checkOutAt case final checkOutAt?) {
      total +=
          day.workedDuration(now: checkOutAt, today: day.date) ?? Duration.zero;
    }
  }
  return total;
}
