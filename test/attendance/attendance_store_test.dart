import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:teqbae_task/features/attendance/data/attendance_store.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_rules.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';

import '../test_database.dart';
import 'attendance_helpers.dart';

void main() {
  late TestDatabase database;
  late AttendanceStore store;

  setUp(() async {
    database = await TestDatabase.create();
    store = AttendanceStore(database.db);
  });

  Matcher throwsViolation(AttendanceViolation violation) => throwsA(
    isA<AttendanceRuleException>().having(
      (e) => e.violation,
      'violation',
      violation,
    ),
  );

  Future<List<String>> pendingIds() async => [
    for (final e in await store.pendingEvents()) e.eventId,
  ];

  test('pending events survive a restart, in order and unchanged', () async {
    // The phone's clock is turned back between taps on different days, so
    // sorting by time would give the wrong order.
    await store.addPending(event(AttendanceType.checkIn, id: 'first'));
    await store.addPending(event(AttendanceType.checkOut, id: 'second'));
    await store.addPending(
      event(
        AttendanceType.checkIn,
        id: 'third',
        date: today.addDays(-1),
        occurredAt: at(-20),
      ),
    );

    await database.reopen();
    store = AttendanceStore(database.db);

    expect(await pendingIds(), ['first', 'second', 'third']);
    final restored = (await store.pendingEvents()).first;
    expect(restored.type, AttendanceType.checkIn);
    expect(restored.companyDate, today);
    expect(restored.occurredAt, at(4));
    expect(restored.occurredAt.isUtc, isTrue);
    expect(restored.latitude, 12.9716);
    expect(restored.accuracyMetres, 8.5);
    expect(restored.isMocked, isTrue);
    expect((await store.day(today)).status, AttendanceStatus.checkedOut);
  });

  test('check-out without check-in is not saved', () async {
    await expectLater(
      store.addPending(event(AttendanceType.checkOut)),
      throwsViolation(AttendanceViolation.checkInRequired),
    );
    expect(await pendingIds(), isEmpty);
  });

  test('simultaneous taps save one event', () async {
    var refused = 0;
    await Future.wait([
      for (var i = 0; i < 5; i++)
        store
            .addPending(event(AttendanceType.checkIn, id: 'tap-$i'))
            .onError<AttendanceRuleException>((_, _) => refused++),
    ]);

    expect(await pendingIds(), hasLength(1));
    expect(refused, 4);
  });

  test('the database itself refuses a second pending check-in', () async {
    await store.addPending(event(AttendanceType.checkIn));
    final row = {
      ...(await database.db.query('attendance_events')).single,
      'seq': null,
      'event_id': 'bypasses-the-rules',
    };
    await expectLater(
      database.db.insert('attendance_events', row),
      throwsA(
        isA<DatabaseException>().having(
          (e) => e.isUniqueConstraintError(),
          'unique constraint',
          isTrue,
        ),
      ),
    );
  });

  test('markSynced moves the day from pending to the server record', () async {
    await store.addPending(event(AttendanceType.checkIn));
    expect((await store.day(today)).hasPending, isTrue);

    await store.markSynced('check_in', record(checkInAt: at(4)));

    final day = await store.day(today);
    expect(day.status, AttendanceStatus.checkedIn);
    expect(day.hasPending, isFalse);
    expect(await pendingIds(), isEmpty);
    await expectLater(
      store.addPending(event(AttendanceType.checkIn, id: 'again')),
      throwsViolation(AttendanceViolation.alreadyCheckedIn),
    );
  });

  test('a rejected event keeps its reason and allows a new attempt', () async {
    await store.addPending(event(AttendanceType.checkIn));
    await store.markRejected(
      'check_in',
      code: 'OUTSIDE_PERMITTED_AREA',
      message: 'Too far away.',
    );

    final rejected = (await store.rejectedEvents()).single;
    expect(rejected.status, SyncStatus.rejected);
    expect(rejected.rejectionCode, 'OUTSIDE_PERMITTED_AREA');
    expect(rejected.rejectionMessage, 'Too far away.');

    await store.addPending(event(AttendanceType.checkIn, id: 'second-try'));
    expect(await pendingIds(), ['second-try']);
  });

  test('a late answer cannot change a final result', () async {
    await store.addPending(event(AttendanceType.checkIn));
    await store.markSynced('check_in', record());
    await store.markRejected('check_in', code: 'X', message: 'late');
    expect(await store.rejectedEvents(), isEmpty);
  });

  test('replaceMonth touches only that month and keeps pending', () async {
    final november = today.addDays(-40);
    await store.replaceMonth('2026-11', [record(date: november)]);
    await store.replaceMonth('2026-12', [record(date: today.addDays(-2))]);
    await store.addPending(event(AttendanceType.checkIn));

    await store.replaceMonth('2026-12', [record(date: today.addDays(-1))]);

    final days = await store.latestDays(limit: 10);
    expect(days.map((d) => d.date), [today, today.addDays(-1), november]);
    expect(days.first.hasPending, isTrue);
  });

  test('latestDays returns the newest five, including pending', () async {
    await store.replaceMonth('2026-12', [
      for (var i = 1; i <= 6; i++) record(date: today.addDays(-i)),
    ]);
    await store.addPending(event(AttendanceType.checkIn));

    final days = await store.latestDays(limit: 5);
    expect(days.map((d) => d.date), [
      for (var i = 0; i < 5; i++) today.addDays(-i),
    ]);
  });
}
