import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/features/attendance/data/attendance_api.dart';
import 'package:teqbae_task/features/attendance/data/attendance_store.dart';
import 'package:teqbae_task/features/attendance/data/sync_service.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';

import '../test_database.dart';
import '../test_server.dart';
import 'attendance_helpers.dart';

/// The real sync code, a real SQLite file and the real mock API over HTTP.
void main() {
  late TestDatabase database;
  late TestServer server;
  late AttendanceStore store;
  late SyncService sync;

  SyncService serviceFor(Dio dio) => SyncService(AttendanceApi(dio), store);

  setUp(() async {
    database = await TestDatabase.create();
    server = await TestServer.start();
    store = AttendanceStore(database.db);
    sync = serviceFor(server.dio);
  });

  Future<void> addCheckIn({String id = 'in'}) =>
      store.addPending(event(AttendanceType.checkIn, id: id));
  Future<void> addCheckOut({String id = 'out'}) =>
      store.addPending(event(AttendanceType.checkOut, id: id));

  Future<List<String>> pendingIds() async => [
    for (final e in await store.pendingEvents()) e.eventId,
  ];

  test('pending events survive a restart and sync in order', () async {
    await addCheckIn();
    await addCheckOut();

    await database.reopen();
    store = AttendanceStore(database.db);
    final result = await serviceFor(server.dio).sync();

    expect(result.synced, 2);
    expect(result.error, isNull);
    expect(await server.acceptedIds(), ['in', 'out']);
    expect(await pendingIds(), isEmpty);
    final day = await store.day(today);
    expect(day.status, AttendanceStatus.checkedOut);
    expect(day.hasPending, isFalse);
  });

  test('timeout after the server saved it: retry adds no duplicate', () async {
    await addCheckIn();
    await server.scenario('timeout_after_commit', times: 1);

    final first = await sync.sync();
    expect(first.error?.type, ExceptionType.timeout);
    expect(await pendingIds(), ['in'], reason: 'the outcome is unknown');
    expect(await server.acceptedIds(), ['in'], reason: 'but it was saved');

    final retry = await sync.sync();
    expect(retry.synced, 1);
    expect(await pendingIds(), isEmpty);
    expect(await server.acceptedIds(), ['in']);
  });

  test('timeout before the server saved it: retry creates it', () async {
    await addCheckIn();
    await server.scenario('timeout_before_commit', times: 1);

    expect((await sync.sync()).error?.type, ExceptionType.timeout);
    expect(await server.acceptedIds(), isEmpty);

    expect((await sync.sync()).synced, 1);
    expect(await server.acceptedIds(), ['in']);
  });

  test(
    'a server error stops the queue, so check-out cannot overtake',
    () async {
      await addCheckIn();
      await addCheckOut();
      await server.scenario('server_error', times: 1);

      final result = await sync.sync();
      expect(result.error?.type, ExceptionType.server);
      expect(await pendingIds(), ['in', 'out']);
      expect(await server.acceptedIds(), isEmpty);

      await sync.sync();
      expect(await server.acceptedIds(), ['in', 'out']);
    },
  );

  test('attendance already exists: rejected, then the queue goes on', () async {
    await addCheckIn();
    await addCheckOut();
    await server.scenario('duplicate_attendance', times: 1);

    final result = await sync.sync();

    expect((result.synced, result.rejected), (1, 1));
    expect(result.error, isNull);
    final rejected = (await store.rejectedEvents()).single;
    expect(rejected.eventId, 'in');
    expect(rejected.rejectionCode, 'ATTENDANCE_ALREADY_EXISTS');
    expect(await server.acceptedIds(), ['other-device-in', 'out']);
    expect((await store.day(today)).status, AttendanceStatus.checkedOut);
  });

  test('after a conflict the phone shows the server record', () async {
    await addCheckIn();
    await server.scenario('duplicate_attendance', times: 1);
    await sync.sync();

    final day = await store.day(today);
    expect(day.status, AttendanceStatus.checkedIn);
    expect(day.hasPending, isFalse);
  });

  test('an invalid event is rejected with the server reason', () async {
    // The server's clock says 13:00 UTC.
    await store.addPending(
      event(AttendanceType.checkIn, id: 'future', occurredAt: at(16)),
    );
    final result = await sync.sync();

    expect(result.rejected, 1);
    final rejected = (await store.rejectedEvents()).single;
    expect(rejected.rejectionCode, 'EVENT_IN_FUTURE');
    expect(rejected.rejectionMessage, contains('in the future'));
    expect((await store.day(today)).status, AttendanceStatus.notCheckedIn);
  });

  test('an unreachable server leaves the event pending', () async {
    await addCheckIn();
    await server.stop();

    expect((await sync.sync()).error, isNotNull);
    expect(await pendingIds(), ['in']);
  });

  for (final (name, status) in [
    ('404 page from a stopped tunnel', 404),
    ('200 page from a Wi-Fi login', 200),
    ('403 from a proxy', 403),
  ]) {
    test('$name never loses the event', () async {
      final other = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => other.close(force: true));
      other.listen((request) async {
        await request.drain<void>();
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.html
          ..write('<html>Not our API</html>');
        await request.response.close();
      });
      await addCheckIn();
      final dio = TestServer.createDio('http://127.0.0.1:${other.port}');
      addTearDown(dio.close);

      final result = await serviceFor(dio).sync();

      expect(result.error, isNotNull);
      expect(await pendingIds(), ['in']);
      expect(await store.rejectedEvents(), isEmpty);
    });
  }

  group('overlapping calls', () {
    late List<String> requests;
    setUp(() {
      requests = [];
      server.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/attendance/events') {
              requests.add((options.data as Map)['eventId'] as String);
            }
            handler.next(options);
          },
        ),
      );
    });

    test('several syncs at once send each event once', () async {
      await addCheckIn();
      await Future.wait([sync.sync(), sync.sync(), sync.sync()]);
      expect(requests, ['in']);
    });

    test('an event added during a sync is sent by that sync', () async {
      await addCheckIn();
      await server.scenario('slow');
      final running = sync.sync();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await addCheckOut();
      final joined = sync.sync();

      expect((await running).synced, 2);
      await joined;
      expect(requests, ['in', 'out']);
    });

    test('a slow refresh cannot erase a new check-in', () async {
      // The server answers with history from before the check-in, but the
      // answer reaches the app late.
      final historyRead = Completer<void>();
      server.dio.interceptors.add(
        InterceptorsWrapper(
          onResponse: (response, handler) async {
            if (response.requestOptions.path == '/attendance') {
              historyRead.complete();
              await Future<void>.delayed(const Duration(milliseconds: 300));
            }
            handler.next(response);
          },
        ),
      );
      await addCheckIn();
      final refresh = sync.refreshHistory(['2026-12']);
      await historyRead.future;
      await Future.wait([refresh, sync.sync()]);

      expect((await store.day(today)).status, AttendanceStatus.checkedIn);
      expect(await store.latestDays(limit: 20), hasLength(8));
    });
  });

  test('a failed refresh keeps the cached history', () async {
    await sync.refreshHistory(['2026-12']);
    await server.scenario('server_error');

    await expectLater(
      sync.refreshHistory(['2026-12']),
      throwsA(isA<CustomException>()),
    );
    expect(await store.latestDays(limit: 5), hasLength(5));
  });
}
