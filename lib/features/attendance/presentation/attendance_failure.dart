import 'package:teqbae_task/core/location/location_service.dart';

import '../data/attendance_recorder.dart';
import '../domain/attendance_event.dart';
import '../domain/attendance_rules.dart';

enum FailureAction { none, openAppSettings, openLocationSettings }

/// What to tell the employee when a check-in or check-out was not saved.
class AttendanceFailure {
  const AttendanceFailure(
    this.title,
    this.message, {
    this.action = FailureAction.none,
  });

  factory AttendanceFailure.from(Object error) => switch (error) {
    AttendanceRuleException(:final violation) => AttendanceFailure(
      switch (violation) {
        AttendanceViolation.alreadyCheckedIn => 'Already checked in',
        AttendanceViolation.checkInRequired => 'Not checked in yet',
        AttendanceViolation.alreadyCheckedOut => 'Already checked out',
        AttendanceViolation.checkOutBeforeCheckIn =>
          'Check your phone\'s clock',
      },
      violation.message,
    ),
    LocationFailedException(:final reason) => _location(reason),
    final OutsideOfficeException e => _outside(e),
    WorkspaceNotLoadedException() => const AttendanceFailure(
      'Office details missing',
      'Connect to the internet once so the app can download your office '
          'location.',
    ),
    _ => const AttendanceFailure(
      'Attendance not saved',
      'The app could not save it on this phone. Check that the phone has free '
          'storage, then try again.',
    ),
  };

  static AttendanceFailure _location(LocationFailureReason reason) =>
      switch (reason) {
        LocationFailureReason.permissionDenied => const AttendanceFailure(
          'Location permission needed',
          'Allow location access so the app can confirm you are at the '
              'office, then try again.',
        ),
        LocationFailureReason.permissionDeniedForever =>
          const AttendanceFailure(
            'Location permission is blocked',
            'Open Settings, allow location access for this app, then try '
                'again.',
            action: FailureAction.openAppSettings,
          ),
        LocationFailureReason.serviceDisabled => const AttendanceFailure(
          'Location is turned off',
          'Turn on location on your phone, then try again.',
          action: FailureAction.openLocationSettings,
        ),
        LocationFailureReason.timeout => const AttendanceFailure(
          'Could not find your location',
          'It took too long. Move near a window or outdoors and try again.',
        ),
        LocationFailureReason.unavailable => const AttendanceFailure(
          'Location unavailable',
          'Your phone could not provide a location. Please try again.',
        ),
      };

  static AttendanceFailure _outside(OutsideOfficeException e) {
    // Android can share only an approximate location, which may be off by
    // kilometres. Telling the employee to move closer would not help.
    if (e.accuracyMetres > e.radiusMetres) {
      return AttendanceFailure(
        'Location is not precise enough',
        'Your location is only accurate to about '
            '${_distance(e.accuracyMetres)}. Allow precise location for this '
            'app in Settings, then try again.',
        action: FailureAction.openAppSettings,
      );
    }
    return AttendanceFailure(
      'You are outside the office area',
      'You are ${_distance(e.distanceMetres)} from the office. You must be '
          'within ${_distance(e.radiusMetres)} to check in or out.',
    );
  }

  static String _distance(double metres) => metres < 1000
      ? '${metres.round()} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';

  final String title;
  final String message;
  final FailureAction action;
}

/// Why the server refused [event], and what it means for the employee.
String rejectionReason(AttendanceEvent event) {
  final name = switch (event.type) {
    AttendanceType.checkIn => 'check-in',
    AttendanceType.checkOut => 'check-out',
  };
  return switch (event.rejectionCode) {
    'ATTENDANCE_ALREADY_EXISTS' =>
      'The server already has a $name for this day, so this one was not '
          'counted.',
    'CHECK_IN_REQUIRED' =>
      'The server has no check-in for this day, so this check-out was not '
          'counted. Please contact HR.',
    'CHECK_OUT_BEFORE_CHECK_IN' =>
      'This check-out is earlier than your check-in. Check the date and time '
          'on your phone.',
    'EVENT_IN_FUTURE' =>
      'Your phone\'s clock is ahead of the real time. Correct the date and '
          'time, then try again.',
    _ => event.rejectionMessage ?? 'The server did not accept this $name.',
  };
}
