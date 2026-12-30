/// A day with no time or timezone, written as `YYYY-MM-DD`.
///
/// Using `DateTime` for days invites bugs: the same instant can be a different
/// day on the phone and at the company.
class CalendarDate implements Comparable<CalendarDate> {
  /// Out-of-range values roll over, as in `DateTime`.
  CalendarDate(int year, int month, int day)
    : _utc = DateTime.utc(year, month, day);

  /// Takes the year, month and day exactly as [value] shows them.
  factory CalendarDate.fromDateTime(DateTime value) =>
      CalendarDate(value.year, value.month, value.day);

  /// Throws [FormatException] for anything but a real `YYYY-MM-DD` date.
  factory CalendarDate.parse(String value) {
    if (_pattern.hasMatch(value)) {
      final date = CalendarDate.fromDateTime(DateTime.parse(value));
      if (date.toString() == value) return date;
    }
    throw FormatException('Not a YYYY-MM-DD date', value);
  }

  static final _pattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  // UTC has no daylight saving, so day arithmetic is always exact.
  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  /// `YYYY-MM`, as used by `GET /attendance`.
  String get monthKey => toString().substring(0, 7);

  CalendarDate addDays(int days) => CalendarDate(year, month, day + days);

  /// Days from this date to [other]. Negative if [other] is earlier.
  int daysUntil(CalendarDate other) => other._utc.difference(_utc).inDays;

  bool isBefore(CalendarDate other) => compareTo(other) < 0;
  bool isAfter(CalendarDate other) => compareTo(other) > 0;

  @override
  int compareTo(CalendarDate other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) => other is CalendarDate && other._utc == _utc;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() =>
      '${'$year'.padLeft(4, '0')}-${'$month'.padLeft(2, '0')}-'
      '${'$day'.padLeft(2, '0')}';
}
