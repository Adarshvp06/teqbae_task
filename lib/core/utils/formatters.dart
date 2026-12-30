import 'package:intl/intl.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';

/// `9:05 AM`. Pass a company wall-clock time.
String formatTime(DateTime companyTime) => DateFormat.jm().format(companyTime);

/// `30 Dec, 9:05 AM`. Pass a company wall-clock time.
String formatDateTime(DateTime companyTime) =>
    '${DateFormat('d MMM').format(companyTime)}, ${formatTime(companyTime)}';

/// `Wed, 30 Dec 2026`.
String formatDay(CalendarDate date) => DateFormat(
  'EEE, d MMM y',
).format(DateTime(date.year, date.month, date.day));

/// `30 Dec`.
String formatShortDay(CalendarDate date) =>
    DateFormat('d MMM').format(DateTime(date.year, date.month, date.day));

/// `Dec 2026`.
String formatMonth(CalendarDate date) =>
    DateFormat('MMM y').format(DateTime(date.year, date.month));

/// `Wed`.
String formatWeekday(CalendarDate date) =>
    DateFormat.E().format(DateTime(date.year, date.month, date.day));

/// `8h 05m`.
String formatDuration(Duration duration) =>
    '${duration.inHours}h ${_twoDigits(duration.inMinutes % 60)}m';

/// `08:05:09`.
String formatElapsed(Duration duration) => [
  duration.inHours,
  duration.inMinutes % 60,
  duration.inSeconds % 60,
].map(_twoDigits).join(':');

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// `1 day`, `3 days`.
String formatDays(int days) => days == 1 ? '1 day' : '$days days';
