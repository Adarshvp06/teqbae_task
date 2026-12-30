import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/config/app_config.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/features/attendance/data/attendance_api.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';
import 'package:teqbae_task/features/dev_tools/data/dev_settings_controller.dart';
import 'package:teqbae_task/features/dev_tools/data/mock_server_api.dart';
import 'package:teqbae_task/features/dev_tools/data/simulated_location_service.dart';
import 'package:teqbae_task/features/dev_tools/domain/dev_settings.dart';

import '../attendance/attendance_helpers.dart';
import '../fakes.dart';
import '../test_database.dart';
import '../test_server.dart';

void main() {
  test('accepts only usable server addresses', () {
    expect(
      parseBaseUrl(' https://a.ngrok-free.app/ '),
      'https://a.ngrok-free.app',
    );
    expect(parseBaseUrl('http://192.168.1.5:8080'), 'http://192.168.1.5:8080');
    for (final bad in [
      '',
      'localhost:8080',
      'ftp://a.com',
      'http://',
      'https://a.com?x=1',
    ]) {
      expect(parseBaseUrl(bad), isNull, reason: bad);
    }
  });

  test('accepts only possible coordinates', () {
    expect(parseCoordinate(' -12.5 ', limit: 90), -12.5);
    for (final bad in ['', 'abc', '91', '-90.1', 'NaN', 'Infinity']) {
      expect(parseCoordinate(bad, limit: 90), isNull, reason: bad);
    }
  });

  group('settings', () {
    late TestDatabase database;
    late ProviderContainer container;

    Future<void> open() async {
      final cache = CacheStore(database.db);
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(database.db),
          ...devToolsOverrides(await loadDevSettings(cache)),
        ],
      );
      addTearDown(container.dispose);
    }

    setUp(() async {
      database = await TestDatabase.create();
      await open();
    });

    DevSettingsController controller() =>
        container.read(devSettingsProvider.notifier);

    test('survive a restart', () async {
      await controller().setApiBaseUrl('http://example.com');
      await controller().setCustomLocation(1.5, 2.5);
      await database.reopen();
      await open();

      final settings = container.read(devSettingsProvider);
      expect(settings.apiBaseUrl, 'http://example.com');
      expect(settings.locationMode, LocationMode.custom);
      expect((settings.customLatitude, settings.customLongitude), (1.5, 2.5));
    });

    test('unreadable settings do not stop the app from opening', () async {
      await CacheStore(database.db).save('dev_settings', {
        'locationMode': 'gone',
      }, fetchedAt: DateTime(2026));
      final settings = await loadDevSettings(CacheStore(database.db));
      expect(settings.locationMode, LocationMode.realGps);
    });

    test('a new address applies to the next request', () async {
      final first = await TestServer.start();
      final second = await TestServer.start();
      final dio = container.read(dioProvider);
      Future<void> checkIn(String id) =>
          AttendanceApi(dio).submit(event(AttendanceType.checkIn, id: id));

      await controller().setApiBaseUrl(first.url);
      await checkIn('one');
      await controller().setApiBaseUrl(second.url);
      await checkIn('two');

      expect(await first.acceptedIds(), ['one']);
      expect(await second.acceptedIds(), ['two']);
      expect(container.read(dioProvider), same(dio));
      expect(dio.options.headers['X-Employee-Id'], AppConfig.employeeId);

      await controller().setApiBaseUrl(null);
      expect(container.read(apiBaseUrlProvider), AppConfig.apiBaseUrl);
    });
  });

  test('each location mode gives the expected distance', () async {
    final database = await TestDatabase.create();
    final server = await TestServer.start();
    final workspaces = WorkspaceRepository(
      server.dio,
      CacheStore(database.db),
      DateTime.now,
    );
    final gps = FakeLocationService(
      const LocationFailure(LocationFailureReason.serviceDisabled),
    );
    var settings = const DevSettings(locationMode: LocationMode.atOffice);
    final location = SimulatedLocationService(
      realGps: gps,
      workspaces: workspaces,
      settings: () => settings,
    );

    // The office is not known before the first download.
    expect(await location.getCurrentLocation(), isA<LocationFailure>());

    final office = (await workspaces.refresh()).office;
    Future<double> distance() async {
      final result = await location.getCurrentLocation() as LocationSuccess;
      expect(result.isMocked, isTrue);
      return office.distanceTo(result.latitude, result.longitude);
    }

    expect(await distance(), 0);
    settings = const DevSettings(locationMode: LocationMode.outsideOffice);
    expect(await distance(), closeTo(500, 1));
    settings = DevSettings(
      locationMode: LocationMode.custom,
      customLatitude: office.latitude + 150 / 111195,
      customLongitude: office.longitude,
    );
    expect(await distance(), closeTo(150, 1));

    expect(gps.calls, 0);
    settings = const DevSettings();
    expect(await location.getCurrentLocation(), same(gps.result));
  });

  group('server behaviour', () {
    late TestServer server;
    late MockServerApi api;

    setUp(() async {
      server = await TestServer.start();
      api = MockServerApi(server.dio);
    });

    Future<Object> submit(String id) => AttendanceApi(server.dio)
        .submit(event(AttendanceType.checkIn, id: id))
        .then<Object>((r) => r, onError: (Object e) => e);

    test('the server knows every scenario in the list', () async {
      for (final scenario in MockScenario.values) {
        await api.setScenario(scenario, onlyNextSubmission: false);
        expect((await api.state()).scenario, scenario);
      }
    });

    test('"only the next" ignores downloads and then ends', () async {
      await api.setScenario(MockScenario.serverError, onlyNextSubmission: true);
      await AttendanceApi(server.dio).fetchMonth('2026-12');
      expect((await api.state()).scenario, MockScenario.serverError);

      expect(await submit('a'), isA<CustomException>());
      expect((await api.state()).scenario, MockScenario.success);
    });

    test('counts stored events, and reset clears them', () async {
      await submit('a');
      expect((await api.state()).attendanceEvents, 1);
      await api.reset();
      expect((await api.state()).attendanceEvents, 0);
    });
  });
}
