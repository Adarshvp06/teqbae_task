import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';
import 'package:teqbae_task/features/leave/data/leave_repository.dart';
import 'package:teqbae_task/features/leave/data/leave_store.dart';
import 'package:teqbae_task/features/leave/domain/leave_draft.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';

import '../test_database.dart';
import '../test_server.dart';

/// Against a real SQLite file and the real mock API. The server has seeded
/// leave on 9-10 Jan (approved), 14-15 Jan (rejected) and 19 Jan (pending).
void main() {
  late TestDatabase database;
  late TestServer server;
  late LeaveRepository repository;

  LeaveRepository create() {
    DateTime now() => DateTime.utc(2026, 12, 30, 13);
    final cache = CacheStore(database.db);
    return LeaveRepository(
      dio: server.dio,
      workspaces: WorkspaceRepository(server.dio, cache, now),
      store: LeaveStore(database.db),
      cache: cache,
      now: now,
    );
  }

  setUp(() async {
    database = await TestDatabase.create();
    server = await TestServer.start();
    repository = create();
  });

  LeaveDraft draft({int from = 2, int to = 3}) => (
    type: LeaveType.casual,
    startDate: CalendarDate(2027, 1, from),
    endDate: CalendarDate(2027, 1, to),
    reason: 'Visiting family',
  );

  Matcher fails(String code) =>
      throwsA(isA<CustomException>().having((e) => e.code, 'code', code));

  test('loaded requests can be viewed offline after a restart', () async {
    expect(await repository.load(), isNull);
    await repository.refresh();
    await server.stop();
    await database.reopen();

    final data = (await create().load())!;
    expect(
      data.requests.map((r) => r.status),
      unorderedEquals(LeaveStatus.values),
    );
    expect(data.balance.availableFor(LeaveType.casual), 10);
    expect(data.clock.today, CalendarDate(2026, 12, 30));
  });

  test('a failed refresh keeps the saved requests', () async {
    await repository.refresh();
    await server.scenario('server_error');
    await expectLater(repository.refresh(), throwsA(isA<CustomException>()));
    expect((await repository.load())!.requests, hasLength(3));
  });

  test('a submitted request is saved as pending', () async {
    await repository.refresh();
    await repository.submit(draft(), requestId: 'new');

    final saved = (await repository.load())!.requests.singleWhere(
      (r) => r.requestId == 'new',
    );
    expect(saved.status, LeaveStatus.pending);
    expect(saved.days, 2);
  });

  test('retry after a timeout creates one request on the server', () async {
    await server.scenario('timeout_after_commit', times: 1);
    await expectLater(
      repository.submit(draft(), requestId: 'new'),
      throwsA(
        isA<CustomException>().having(
          (e) => e.type,
          'type',
          ExceptionType.timeout,
        ),
      ),
    );
    await repository.submit(draft(), requestId: 'new');

    await repository.refresh();
    final data = (await repository.load())!;
    expect(data.requests.where((r) => r.requestId == 'new'), hasLength(1));
    expect(data.balance.availableFor(LeaveType.casual), 8);
  });

  test('server validation errors reach the app with their field', () async {
    await server.scenario('leave_rejected', times: 1);
    await expectLater(
      repository.submit(draft(), requestId: 'a'),
      throwsA(
        isA<CustomException>()
            .having((e) => e.code, 'code', 'LEAVE_POLICY_BLOCKED')
            .having((e) => e.fieldErrors.keys, 'fields', ['startDate']),
      ),
    );
    // A rule the phone could not check with an old list.
    await expectLater(
      repository.submit(draft(from: 9, to: 9), requestId: 'b'),
      fails('LEAVE_OVERLAP'),
    );
    expect((await repository.load())?.requests, isNull);
  });

  test('decisions made by HR reach the app', () async {
    await repository.submit(draft(), requestId: 'new');
    for (final (id, decision) in [
      ('new', 'approve'),
      ('seed-leave-3', 'reject'),
    ]) {
      await server.admin('POST', 'leave/decision', {
        'employeeId': 'EMP-1042',
        'requestId': id,
        'decision': decision,
      });
    }
    await repository.refresh();

    final data = (await repository.load())!;
    LeaveStatus status(String id) =>
        data.requests.singleWhere((r) => r.requestId == id).status;
    expect(status('new'), LeaveStatus.approved);
    expect(status('seed-leave-3'), LeaveStatus.rejected);
    expect(data.balance.availableFor(LeaveType.casual), 8);
    expect(data.balance.availableFor(LeaveType.sick), 8);
  });

  test('a download started before a submission cannot undo it', () async {
    // The server answers with the old list, but the answer arrives late.
    final oldListRead = Completer<void>();
    server.dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final isList =
              response.requestOptions.path == '/leave/requests' &&
              response.requestOptions.method == 'GET';
          if (isList && !oldListRead.isCompleted) {
            oldListRead.complete();
            await Future<void>.delayed(const Duration(milliseconds: 300));
          }
          handler.next(response);
        },
      ),
    );
    final refresh = repository.refresh();
    await oldListRead.future;
    await repository.submit(draft(), requestId: 'new');
    await refresh;

    final data = (await repository.load())!;
    expect(data.requests.map((r) => r.requestId), contains('new'));
    expect(data.balance.availableFor(LeaveType.casual), 8);
  });
}
