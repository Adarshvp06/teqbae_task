import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/time/company_clock.dart';

void main() {
  group('CalendarDate', () {
    test('parses and prints YYYY-MM-DD', () {
      final date = CalendarDate.parse('2026-02-03');
      expect('$date', '2026-02-03');
      expect(date.monthKey, '2026-02');
      expect(date, CalendarDate(2026, 2, 3));
    });

    test('refuses dates that do not exist or have another format', () {
      for (final bad in ['2026-02-31', '2026-2-3', '03-02-2026', '']) {
        expect(() => CalendarDate.parse(bad), throwsFormatException);
      }
    });

    test('counts days across months and leap years', () {
      expect(CalendarDate(2028, 2, 28).daysUntil(CalendarDate(2028, 3, 1)), 2);
      expect(CalendarDate(2027, 1, 1).addDays(-1), CalendarDate(2026, 12, 31));
    });
  });

  group('CompanyClock', () {
    CompanyClock at(DateTime now, [String zone = 'Asia/Kolkata']) =>
        CompanyClock(zone, now: () => now);

    test('the date changes at company midnight', () {
      // Midnight in Kolkata is 18:30 UTC.
      expect(
        at(DateTime.utc(2026, 12, 30, 18, 29, 59)).today,
        CalendarDate(2026, 12, 30),
      );
      expect(
        at(DateTime.utc(2026, 12, 30, 18, 30)).today,
        CalendarDate(2026, 12, 31),
      );
    });

    test('the same instant is a different day in another timezone', () {
      final instant = DateTime.utc(2026, 12, 30, 20);
      expect(at(instant).today, CalendarDate(2026, 12, 31));
      expect(at(instant, 'America/New_York').today, CalendarDate(2026, 12, 30));
    });

    test('shows company wall-clock time', () {
      final instant = DateTime.utc(2026, 12, 30, 4);
      final shown = at(instant).toCompanyTime(instant);
      expect((shown.hour, shown.minute), (9, 30));
    });
  });
}
