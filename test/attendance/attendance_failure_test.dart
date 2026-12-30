import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/features/attendance/data/attendance_recorder.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_rules.dart';
import 'package:teqbae_task/features/attendance/presentation/attendance_failure.dart';

import 'attendance_helpers.dart';

void main() {
  AttendanceFailure forReason(LocationFailureReason reason) =>
      AttendanceFailure.from(LocationFailedException(reason));

  AttendanceFailure outside(double distance, {double accuracy = 10}) =>
      AttendanceFailure.from(
        OutsideOfficeException(
          distanceMetres: distance,
          radiusMetres: 200,
          accuracyMetres: accuracy,
        ),
      );

  test('every location problem has its own message', () {
    final messages = LocationFailureReason.values.map(
      (r) => forReason(r).message,
    );
    expect(messages.toSet(), hasLength(LocationFailureReason.values.length));
  });

  test('offers the settings page that fixes the problem', () {
    expect(
      forReason(LocationFailureReason.permissionDeniedForever).action,
      FailureAction.openAppSettings,
    );
    expect(
      forReason(LocationFailureReason.serviceDisabled).action,
      FailureAction.openLocationSettings,
    );
    expect(
      forReason(LocationFailureReason.permissionDenied).action,
      FailureAction.none,
    );
  });

  test('outside the office states distance and limit', () {
    expect(outside(450).message, contains('450 m from the office'));
    expect(outside(450).message, contains('within 200 m'));
    expect(outside(13800000).message, contains('13800.0 km'));
  });

  test('an approximate location asks for precise location instead', () {
    final failure = outside(1500, accuracy: 2000);
    expect(failure.title, 'Location is not precise enough');
    expect(failure.action, FailureAction.openAppSettings);
  });

  test('each broken rule has its own title and message', () {
    final failures = [
      for (final violation in AttendanceViolation.values)
        AttendanceFailure.from(AttendanceRuleException(violation)),
    ];
    expect(failures.map((f) => f.title).toSet(), hasLength(failures.length));
    expect(failures.map((f) => f.message).toSet(), hasLength(failures.length));
  });

  test('a failed save says that nothing was saved', () {
    final failure = AttendanceFailure.from(StateError('disk full'));
    expect(failure.title, 'Attendance not saved');
    expect(failure.message, isNot(contains('disk full')));
  });

  group('rejection reasons', () {
    String reason(AttendanceType type, String? code, [String? message]) =>
        rejectionReason(
          AttendanceEvent(
            eventId: 'x',
            type: type,
            companyDate: today,
            occurredAt: at(4),
            latitude: 0,
            longitude: 0,
            accuracyMetres: 1,
            isMocked: false,
            status: SyncStatus.rejected,
            rejectionCode: code,
            rejectionMessage: message,
          ),
        );

    test('name the event and leave out raw dates', () {
      const code = 'ATTENDANCE_ALREADY_EXISTS';
      const message = 'A check-in already exists for 2026-12-30.';
      final checkIn = reason(AttendanceType.checkIn, code, message);
      expect(checkIn, contains('already has a check-in for this day'));
      expect(checkIn, isNot(contains('2026')));
      expect(
        reason(AttendanceType.checkOut, code, message),
        contains('already has a check-out for this day'),
      );
    });

    test('an unknown code shows the server message, or a general one', () {
      expect(
        reason(AttendanceType.checkIn, 'NEW', 'Office closed.'),
        'Office closed.',
      );
      expect(
        reason(AttendanceType.checkOut, null),
        'The server did not accept this check-out.',
      );
    });
  });
}
