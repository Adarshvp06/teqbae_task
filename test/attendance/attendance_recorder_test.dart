import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/features/attendance/data/attendance_recorder.dart';
import 'package:teqbae_task/features/attendance/data/attendance_store.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_rules.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import '../fakes.dart';
import '../test_database.dart';
import '../test_server.dart';
import 'attendance_helpers.dart';

LocationSuccess locationAt(double latitude) => LocationSuccess(
  latitude: latitude,
  longitude: 77.5946,
  accuracyMetres: 5,
  isMocked: false,
);

void main() {
  late AttendanceStore store;
  late WorkspaceRepository workspaces;
  late FakeLocationService location;
  late AttendanceRecorder recorder;
  late DateTime now;
  var ids = 0;

  setUp(() async {
    final database = await TestDatabase.create();
    final server = await TestServer.start();
    now = at(4);
    store = AttendanceStore(database.db);
    workspaces = WorkspaceRepository(
      server.dio,
      CacheStore(database.db),
      () => now,
    );
    location = FakeLocationService(locationAt(12.9716));
    recorder = AttendanceRecorder(
      store: store,
      workspaces: workspaces,
      location: location,
      now: () => now,
      newId: () => 'id-${ids++}',
    );
    // Load once while online. After this, nothing may use the network.
    await workspaces.refresh();
    await server.stop();
  });

  test('saves check-in and check-out while offline', () async {
    final checkIn = await recorder.record(AttendanceType.checkIn);
    now = at(12);
    final checkOut = await recorder.record(AttendanceType.checkOut);

    expect(checkIn.companyDate, today);
    expect(checkIn.occurredAt, at(4));
    expect(checkIn.eventId, isNot(checkOut.eventId));
    expect((await store.pendingEvents()).map((e) => e.type), [
      AttendanceType.checkIn,
      AttendanceType.checkOut,
    ]);
  });

  test('check-out without check-in is rejected before using GPS', () async {
    await expectLater(
      recorder.record(AttendanceType.checkOut),
      throwsA(isA<AttendanceRuleException>()),
    );
    expect(location.calls, 0);
    expect(await store.pendingEvents(), isEmpty);
  });

  test('a double tap saves one event', () async {
    final results = await Future.wait([
      for (var i = 0; i < 2; i++)
        recorder
            .record(AttendanceType.checkIn)
            .then<Object>((e) => e, onError: (Object e) => e),
    ]);

    expect(results.whereType<AttendanceEvent>(), hasLength(1));
    expect(results.whereType<AttendanceRuleException>(), hasLength(1));
    expect(await store.pendingEvents(), hasLength(1));
  });

  test('outside the office reports the distance and saves nothing', () async {
    location.result = locationAt(12.9716 + 500 / 111195);
    await expectLater(
      recorder.record(AttendanceType.checkIn),
      throwsA(
        isA<OutsideOfficeException>()
            .having((e) => e.distanceMetres, 'distance', closeTo(500, 1))
            .having((e) => e.radiusMetres, 'radius', 200),
      ),
    );
    expect(await store.pendingEvents(), isEmpty);
  });

  test('every location failure is passed on and saves nothing', () async {
    for (final reason in LocationFailureReason.values) {
      location.result = LocationFailure(reason);
      await expectLater(
        recorder.record(AttendanceType.checkIn),
        throwsA(
          isA<LocationFailedException>().having(
            (e) => e.reason,
            'reason',
            reason,
          ),
        ),
      );
    }
    expect(await store.pendingEvents(), isEmpty);
  });

  test('needs the office to have been downloaded once', () async {
    final empty = await TestDatabase.create();
    final fresh = AttendanceRecorder(
      store: AttendanceStore(empty.db),
      workspaces: WorkspaceRepository(Dio(), CacheStore(empty.db), () => now),
      location: location,
      now: () => now,
      newId: () => 'x',
    );
    await expectLater(
      fresh.record(AttendanceType.checkIn),
      throwsA(isA<WorkspaceNotLoadedException>()),
    );
  });

  test('the cached workspace keeps its download time', () async {
    final cached = (await workspaces.cached())!;
    expect(cached.workspace.employee.id, 'EMP-1042');
    expect(cached.fetchedAt, at(4));
  });

  test('a range changed by HR applies after the next download', () async {
    final database = await TestDatabase.create();
    final server = await TestServer.start();
    final online = WorkspaceRepository(
      server.dio,
      CacheStore(database.db),
      () => now,
    );
    await server.admin('PUT', 'employees/EMP-1042', {
      'name': 'Asha Menon',
      'department': 'Product Engineering',
      'radiusMetres': 600,
    });
    await online.refresh();
    location.result = locationAt(12.9716 + 500 / 111195);

    await AttendanceRecorder(
      store: AttendanceStore(database.db),
      workspaces: online,
      location: location,
      now: () => now,
      newId: () => 'x',
    ).record(AttendanceType.checkIn);
    expect(await AttendanceStore(database.db).pendingEvents(), hasLength(1));
  });
}
