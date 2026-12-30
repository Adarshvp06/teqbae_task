import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late TestApi api;
  setUp(() => api = TestApi());

  Future<ApiResult> send(Object? event) =>
      api.post('/attendance/events', event);

  test('slow answers late but correctly', () async {
    await api.scenario('slow');
    final watch = Stopwatch()..start();
    final result = await api.get('/employee/me');

    expect(result.status, 200);
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(50));
  });

  test('server_error saves nothing', () async {
    await api.scenario('server_error');
    expect((await api.get('/employee/me')).status, 500);
    expect((await send(checkIn())).status, 500);
    expect(await api.storedEvents(), isEmpty);
  });

  test(
    'timeout_before_commit saves nothing, so the retry creates it',
    () async {
      await api.scenario('timeout_before_commit', times: 1);
      expect((await send(checkIn())).status, 504);
      expect(await api.storedEvents(), isEmpty);

      expect((await send(checkIn())).status, 201);
    },
  );

  test('duplicate_attendance conflicts for check-in and check-out', () async {
    await api.scenario('duplicate_attendance', times: 1);
    final first = await send(checkIn());
    expect(first.status, 409);
    expect(first.errorCode, 'ATTENDANCE_ALREADY_EXISTS');

    await api.scenario('duplicate_attendance', times: 1);
    final second = await send(checkOut());
    expect(second.status, 409);
    expect(second.errorCode, 'ATTENDANCE_ALREADY_EXISTS');

    // The history shows the other device's attendance.
    final history = (await api.get('/attendance?month=2026-12')).body;
    expect(history['records'].first['checkInEventId'], 'other-device-in-1');
    expect(history['records'].first['checkOutEventId'], 'other-device-out-1');
  });

  test('leave_rejected refuses a request that is otherwise valid', () async {
    await api.scenario('leave_rejected', times: 1);
    final result = await api.post('/leave/requests', leave());
    expect(result.status, 422);
    expect(result.errorCode, 'LEAVE_POLICY_BLOCKED');
    expect(result.fields.keys, ['startDate']);

    expect((await api.post('/leave/requests', leave())).status, 201);
  });

  test('times is used up only by matching requests', () async {
    await api.scenario('server_error', times: 1, method: 'POST');
    expect((await api.get('/employee/me')).status, 200);
    expect((await send(checkIn())).status, 500);
    expect((await send(checkIn())).status, 201);
  });

  test('an unknown scenario or invalid times is refused', () async {
    expect((await api.scenario('nope')).status, 422);
    expect((await api.scenario('slow', times: 0)).status, 422);
  });

  test('reset restores the seed data and the success scenario', () async {
    await send(checkIn());
    await api.scenario('server_error');
    await api.post('/__admin/reset');

    expect(await api.storedEvents(), isEmpty);
    expect((await api.get('/employee/me')).status, 200);
  });

  test('over HTTP: client times out, server saved it, retry is safe', () async {
    final mock = MockServer(
      now: () => fixedNow,
      config: const MockServerConfig(timeoutDelay: Duration(seconds: 2)),
    );
    final server = await mock.start(port: 0);
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });

    Future<(int, dynamic)> call(String method, String path, [Object? b]) async {
      final request = await client.open(method, '127.0.0.1', server.port, path);
      if (b != null) request.write(jsonEncode(b));
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      return (response.statusCode, jsonDecode(text));
    }

    await call('POST', '/__admin/scenario', {
      'name': 'timeout_after_commit',
      'times': 1,
    });
    await expectLater(
      call(
        'POST',
        '/attendance/events',
        checkIn(),
      ).timeout(const Duration(milliseconds: 500)),
      throwsA(isA<TimeoutException>()),
    );

    final (status, body) = await call('POST', '/attendance/events', checkIn());
    expect(status, 200);
    expect(body['replayed'], isTrue);

    final (_, state) = await call('GET', '/__admin/state');
    final stored = (state['attendanceEvents'] as List).where(
      (e) => e['eventId'] == 'in-1',
    );
    expect(stored, hasLength(1));
  });
}
