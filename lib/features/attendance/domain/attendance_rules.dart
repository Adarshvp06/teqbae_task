import 'attendance_event.dart';
import 'day_attendance.dart';

enum AttendanceViolation {
  alreadyCheckedIn('You have already checked in today.'),
  checkInRequired('Check in before you check out.'),
  alreadyCheckedOut('You have already checked out today.'),
  checkOutBeforeCheckIn(
    'Check-out cannot be earlier than check-in. Check your phone\'s clock.',
  );

  const AttendanceViolation(this.message);

  final String message;
}

class AttendanceRuleException implements Exception {
  const AttendanceRuleException(this.violation);

  final AttendanceViolation violation;

  @override
  String toString() => violation.message;
}

/// Returns why [type] is not allowed on [day], or null if it is allowed.
AttendanceViolation? checkAttendanceRules({
  required DayAttendance day,
  required AttendanceType type,
  required DateTime occurredAt,
}) {
  switch (type) {
    case AttendanceType.checkIn:
      return day.status == AttendanceStatus.notCheckedIn
          ? null
          : AttendanceViolation.alreadyCheckedIn;
    case AttendanceType.checkOut:
      final checkInAt = day.checkInAt;
      if (checkInAt == null) return AttendanceViolation.checkInRequired;
      if (day.checkOutAt != null) return AttendanceViolation.alreadyCheckedOut;
      if (occurredAt.isBefore(checkInAt)) {
        return AttendanceViolation.checkOutBeforeCheckIn;
      }
      return null;
  }
}
