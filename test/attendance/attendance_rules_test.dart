import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_record.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_rules.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';

import 'attendance_helpers.dart';

void main() {
  DayAttendance day({
    AttendanceRecord? server,
    List<AttendanceEvent> events = const [],
  }) => DayAttendance.merge(date: today, record: server, events: events);

  AttendanceViolation? check(
    DayAttendance day,
    AttendanceType type, {
    DateTime? occurredAt,
  }) => checkAttendanceRules(
    day: day,
    type: type,
    occurredAt: occurredAt ?? at(12),
  );

  group('rules', () {
    test('check-out without check-in is rejected', () {
      expect(
        check(day(), AttendanceType.checkOut),
        AttendanceViolation.checkInRequired,
      );
    });

    test('check-in, then check-out, then nothing more', () {
      expect(check(day(), AttendanceType.checkIn), isNull);

      final checkedIn = day(server: record());
      expect(
        check(checkedIn, AttendanceType.checkIn),
        AttendanceViolation.alreadyCheckedIn,
      );
      expect(check(checkedIn, AttendanceType.checkOut), isNull);

      final checkedOut = day(server: record(checkOutAt: at(11)));
      expect(
        check(checkedOut, AttendanceType.checkIn),
        AttendanceViolation.alreadyCheckedIn,
      );
      expect(
        check(checkedOut, AttendanceType.checkOut),
        AttendanceViolation.alreadyCheckedOut,
      );
    });

    test('a pending check-in counts, so offline check-out is allowed', () {
      final offline = day(events: [event(AttendanceType.checkIn)]);
      expect(check(offline, AttendanceType.checkOut), isNull);
      expect(
        check(offline, AttendanceType.checkIn),
        AttendanceViolation.alreadyCheckedIn,
      );
    });

    test('check-out cannot be earlier than check-in', () {
      expect(
        check(
          day(server: record()),
          AttendanceType.checkOut,
          occurredAt: at(3),
        ),
        AttendanceViolation.checkOutBeforeCheckIn,
      );
    });
  });

  group('merging server record and events', () {
    test('no data means not checked in', () {
      expect(day().status, AttendanceStatus.notCheckedIn);
      expect(day().hasPending, isFalse);
    });

    test('a pending check-out completes a synced check-in', () {
      final merged = day(
        server: record(),
        events: [event(AttendanceType.checkOut)],
      );
      expect(merged.status, AttendanceStatus.checkedOut);
      expect(merged.isCheckInPending, isFalse);
      expect(merged.isCheckOutPending, isTrue);
    });

    test('the server time wins over a pending event', () {
      final merged = day(
        server: record(checkInAt: at(3)),
        events: [event(AttendanceType.checkIn)],
      );
      expect(merged.checkInAt, at(3));
      expect(merged.hasPending, isFalse);
    });

    test('rejected events and other days are ignored', () {
      final merged = day(
        events: [
          event(AttendanceType.checkIn, status: SyncStatus.rejected),
          event(AttendanceType.checkIn, id: 'old', date: today.addDays(-1)),
        ],
      );
      expect(merged.status, AttendanceStatus.notCheckedIn);
    });
  });

  group('worked duration', () {
    test('runs until check-out, then stops', () {
      expect(
        day(server: record()).workedDuration(now: at(6, 15), today: today),
        const Duration(hours: 2, minutes: 15),
      );
      expect(
        day(
          server: record(checkOutAt: at(12)),
        ).workedDuration(now: at(20), today: today),
        const Duration(hours: 8),
      );
    });

    test('is unknown without check-in or for a missed check-out', () {
      expect(day().workedDuration(now: at(6), today: today), isNull);
      expect(
        day(
          server: record(),
        ).workedDuration(now: at(30), today: today.addDays(1)),
        isNull,
      );
    });

    test('is never negative', () {
      expect(
        day(server: record()).workedDuration(now: at(3), today: today),
        Duration.zero,
      );
    });
  });

  test('office permits 190 m but not 210 m', () {
    const office = Office(
      name: 'HQ',
      latitude: 12.9716,
      longitude: 77.5946,
      radiusMetres: 200,
    );
    // One degree of latitude is about 111,195 m.
    expect(office.permits(12.9716 + 190 / 111195, 77.5946), isTrue);
    expect(office.permits(12.9716 + 210 / 111195, 77.5946), isFalse);
    expect(
      office.distanceTo(12.9716 + 210 / 111195, 77.5946),
      closeTo(210, 0.5),
    );
  });

  test('the total counts finished days only', () {
    final days = [
      DayAttendance.merge(date: today, record: record()), // still working
      DayAttendance.merge(
        date: today.addDays(-1),
        record: record(
          date: today.addDays(-1),
          checkInAt: at(4 - 24),
          checkOutAt: at(12 - 24),
        ),
      ),
      DayAttendance.merge(
        date: today.addDays(-2),
        record: record(
          date: today.addDays(-2),
          checkInAt: at(4 - 48),
          checkOutAt: at(6 - 48, 30),
        ),
      ),
    ];
    expect(totalWorked(days), const Duration(hours: 10, minutes: 30));
    expect(totalWorked(const []), Duration.zero);
  });
}
