import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';
import 'package:teqbae_task/features/leave/domain/leave_validator.dart';

void main() {
  final today = CalendarDate(2026, 12, 30);
  CalendarDate jan(int day) => CalendarDate(2027, 1, day);

  LeaveRequest existing(int from, int to, LeaveStatus status) => LeaveRequest(
    requestId: 'r-$from',
    type: LeaveType.casual,
    startDate: jan(from),
    endDate: jan(to),
    reason: 'Existing request',
    status: status,
  );

  final requests = [
    existing(10, 12, LeaveStatus.approved),
    existing(15, 15, LeaveStatus.pending),
    existing(20, 22, LeaveStatus.rejected),
  ];

  Map<LeaveField, String> validate({
    LeaveType? type = LeaveType.casual,
    CalendarDate? start,
    CalendarDate? end,
    String reason = 'Visiting family',
  }) => validateLeave(
    type: type,
    startDate: start,
    endDate: end,
    reason: reason,
    today: today,
    balance: const LeaveBalance({LeaveType.casual: 5, LeaveType.sick: 2}),
    existing: requests,
  );

  test('accepts a valid request, including one that starts today', () {
    expect(validate(start: jan(2), end: jan(3)), isEmpty);
    expect(validate(start: today, end: today), isEmpty);
  });

  test('reports every missing field at once', () {
    expect(
      validate(type: null, reason: '').keys,
      unorderedEquals(LeaveField.values),
    );
  });

  test('start date cannot be before the company date', () {
    final errors = validate(start: today.addDays(-1), end: jan(1));
    expect(errors.keys, [LeaveField.startDate]);
  });

  test('end date cannot be before start date', () {
    final errors = validate(start: jan(3), end: jan(2));
    expect(errors.keys, [LeaveField.endDate]);
  });

  test('reason needs 10 non-whitespace characters', () {
    Iterable<LeaveField> fields(String reason) =>
        validate(start: jan(2), end: jan(2), reason: reason).keys;

    expect(fields('a b c d e f g h i\n\t '), [LeaveField.reason]); // 9
    expect(fields('a b c d e f g h i j'), isEmpty); // 10
  });

  test('days cannot exceed the balance of that leave type', () {
    expect(validate(start: jan(1), end: jan(5)), isEmpty); // 5 of 5
    expect(validate(start: jan(1), end: jan(6)).keys, [LeaveField.endDate]);
    expect(
      validate(
        type: LeaveType.sick,
        start: jan(1),
        end: jan(3),
      )[LeaveField.endDate],
      'You selected 3 days but have 2 available.',
    );
  });

  group('overlapping leave dates are rejected', () {
    for (final (name, from, to) in [
      ('shares the first day', 9, 10),
      ('shares the last day', 12, 13),
      ('is inside', 11, 11),
      ('contains it', 9, 13),
      ('hits a pending request', 15, 15),
    ]) {
      test(name, () {
        expect(
          validate(start: jan(from), end: jan(to))[LeaveField.startDate],
          contains('overlap'),
        );
      });
    }

    test('but adjacent days and rejected requests are fine', () {
      expect(validate(start: jan(13), end: jan(14)), isEmpty);
      expect(validate(start: jan(20), end: jan(22)), isEmpty);
    });
  });
}
