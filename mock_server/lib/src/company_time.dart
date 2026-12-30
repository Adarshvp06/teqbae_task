import 'package:timezone/timezone.dart' as tz;

/// Converts between instants and company calendar dates (`YYYY-MM-DD`).
class CompanyTime {
  CompanyTime(String timezone, this._now)
    : _location = tz.getLocation(timezone);

  final tz.Location _location;
  final DateTime Function() _now;

  DateTime get nowUtc => _now().toUtc();

  String get today => dateOf(nowUtc);

  String dateOf(DateTime instant) =>
      formatDate(tz.TZDateTime.from(instant, _location));

  /// The UTC instant of a wall-clock time at the company.
  DateTime instantAt(String date, int hour, int minute) {
    final day = parseDate(date)!;
    return tz.TZDateTime(
      _location,
      day.year,
      day.month,
      day.day,
      hour,
      minute,
    ).toUtc();
  }
}

String formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Strict: `DateTime.parse` would silently turn 2026-02-31 into 3 March.
DateTime? parseDate(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  return parsed != null && formatDate(parsed) == value ? parsed : null;
}

String addDays(String date, int days) =>
    formatDate(parseDate(date)!.add(Duration(days: days)));
