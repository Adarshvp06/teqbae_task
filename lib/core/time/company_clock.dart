import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'calendar_date.dart';

/// Answers "what day and time is it at the company?", whatever timezone the
/// phone is set to.
class CompanyClock {
  /// [timezone] is an IANA name such as `Asia/Kolkata`. Tests pass [now] to
  /// fix the time.
  CompanyClock(String timezone, {DateTime Function() now = DateTime.now})
    : _now = now,
      _location = _find(timezone);

  static bool _loaded = false;

  static tz.Location _find(String name) {
    if (!_loaded) {
      tz_data.initializeTimeZones();
      _loaded = true;
    }
    return tz.getLocation(name);
  }

  final DateTime Function() _now;
  final tz.Location _location;

  DateTime get nowUtc => _now().toUtc();

  CalendarDate get today => dateOf(nowUtc);

  CalendarDate dateOf(DateTime instant) =>
      CalendarDate.fromDateTime(toCompanyTime(instant));

  /// For display: the company's wall-clock time at [instant].
  DateTime toCompanyTime(DateTime instant) =>
      tz.TZDateTime.from(instant, _location);
}
