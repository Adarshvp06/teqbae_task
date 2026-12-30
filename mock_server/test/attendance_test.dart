import 'package:mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late TestApi api;
  setUp(() => api = TestApi());

  Future<ApiResult> send(Object? event) =>
      api.post('/attendance/events', event);

  test(
    'employee response carries the configured office and timezone',
    () async {
      api = TestApi(
        config: const MockServerConfig(
          officeLatitude: 1,
          officeLongitude: 2,
          radiusMetres: 50,
          timezone: 'Asia/Dubai',
        ),
      );
      final body = (await api.get('/employee/me')).body;

      expect(body['employee'].keys, containsAll(['id', 'name', 'department']));
      expect(body['office'], containsPair('latitude', 1));
      expect(body['office'], containsPair('longitude', 2));
      expect(body['office'], containsPair('radiusMetres', 50));
      expect(body['companyTimezone'], 'Asia/Dubai');
    },
  );

  test('history returns only the requested month, newest first', () async {
    api = TestApi(now: () => DateTime.utc(2027, 1, 3, 4));
    final january = (await api.get('/attendance?month=2027-01')).body;
    final december = (await api.get('/attendance?month=2026-12')).body;

    expect(january['records'].map((r) => r['date']), [
      '2027-01-02',
      '2027-01-01',
    ]);
    expect(december['records'], hasLength(5));
  });

  test('history rejects a missing or invalid month', () async {
    for (final path in ['/attendance', '/attendance?month=2026-13']) {
      final result = await api.get(path);
      expect(result.status, 400);
      expect(result.errorCode, 'INVALID_MONTH');
    }
  });

  test('check-in then check-out completes one record', () async {
    expect((await send(checkIn())).status, 201);
    final result = await send(checkOut());

    expect(result.status, 201);
    expect(result.body['record'], {
      'date': today,
      'checkInAt': '2026-12-30T03:35:00.000Z',
      'checkInEventId': 'in-1',
      'checkOutAt': '2026-12-30T03:50:00.000Z',
      'checkOutEventId': 'out-1',
    });
  });

  test('check-out without check-in is rejected', () async {
    final result = await send(checkOut());

    expect(result.status, 422);
    expect(result.errorCode, 'CHECK_IN_REQUIRED');
    expect(await api.storedEvents(), isEmpty);
  });

  test('check-out earlier than check-in is rejected', () async {
    await send(checkIn());
    final result = await send(checkOut(at: '2026-12-30T03:00:00Z'));
    expect(result.errorCode, 'CHECK_OUT_BEFORE_CHECK_IN');
  });

  group('idempotency', () {
    test(
      'a retry returns the original result and stores nothing new',
      () async {
        final first = await send(checkIn());
        final retry = await send(checkIn());

        expect(retry.status, 200);
        expect(retry.body['replayed'], isTrue);
        expect(retry.body['record'], first.body['record']);
        expect(await api.storedEvents(), hasLength(1));
      },
    );

    test('simultaneous identical requests store one event', () async {
      final results = await Future.wait([
        for (var i = 0; i < 5; i++) send(checkIn()),
      ]);

      expect(results.where((r) => r.status == 201), hasLength(1));
      expect(results.where((r) => r.status == 200), hasLength(4));
      expect(await api.storedEvents(), hasLength(1));
    });

    test('a second check-in with another id is a conflict', () async {
      await send(checkIn());
      final result = await send(checkIn(id: 'in-2'));

      expect(result.status, 409);
      expect(result.errorCode, 'ATTENDANCE_ALREADY_EXISTS');
      expect(await api.storedEvents(), hasLength(1));
    });

    test('a second check-out with another id is a conflict', () async {
      await send(checkIn());
      await send(checkOut());
      final result = await send(checkOut(id: 'out-2'));

      expect(result.status, 409);
      expect(result.errorCode, 'ATTENDANCE_ALREADY_EXISTS');
    });

    test('reusing an id for different content is refused', () async {
      await send(checkIn());
      final result = await send(checkOut(id: 'in-1'));

      expect(result.status, 409);
      expect(result.errorCode, 'IDEMPOTENCY_KEY_REUSED');
    });
  });

  test('allows 190 m from the office and rejects 210 m', () async {
    // One degree of latitude is about 111,195 m.
    final outside = await send(checkIn(lat: 12.9716 + 210 / 111195));
    expect(outside.errorCode, 'OUTSIDE_PERMITTED_AREA');
    expect(outside.body['error']['message'], contains('210 m'));

    final inside = await send(checkIn(lat: 12.9716 + 190 / 111195));
    expect(inside.status, 201);
  });

  test('the date comes from the company timezone, not UTC', () async {
    // 20:00 UTC on 29 Dec is 01:30 on 30 Dec in Kolkata.
    final result = await send(checkIn(at: '2026-12-29T20:00:00Z'));
    expect(result.body['record']['date'], today);
  });

  test('an event in the future is rejected', () async {
    final result = await send(checkIn(at: '2026-12-30T04:06:00Z'));
    expect(result.errorCode, 'EVENT_IN_FUTURE');
  });

  test('a malformed event lists every invalid field', () async {
    final result = await send({
      'type': 'lunch',
      'occurredAt': '2026-12-30T09:05:00', // no offset
      'latitude': 91,
    });

    expect(result.status, 422);
    expect(
      result.fields.keys,
      unorderedEquals([
        'eventId',
        'type',
        'occurredAt',
        'latitude',
        'longitude',
      ]),
    );
  });

  test(
    'invalid JSON and unknown paths use the standard error format',
    () async {
      expect((await send('{oops')).errorCode, 'INVALID_JSON');
      expect((await send([1])).errorCode, 'INVALID_JSON');
      final missing = await api.get('/nope');
      expect(missing.status, 404);
      expect(missing.errorCode, 'NOT_FOUND');
    },
  );
}
