import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/core/time/now_provider.dart';
import 'package:teqbae_task/features/dev_tools/data/dev_settings_controller.dart';
import 'package:teqbae_task/features/dev_tools/domain/dev_settings.dart';
import 'package:teqbae_task/main.dart';

import 'fakes.dart';
import 'test_database.dart';
import 'test_server.dart';

/// The demonstration script on the whole app: real screens, real SQLite file
/// and the real mock API over HTTP. Only GPS, connectivity and the clock are
/// simulated.
void main() {
  late TestDatabase database;
  late TestServer server;
  late FakeNetworkMonitor network;
  late FakeLocationService location;
  late DateTime now;

  setUp(() async {
    // Widget tests normally answer every request with a fake 400.
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    database = await TestDatabase.create();
    server = await TestServer.start();
    network = FakeNetworkMonitor();
    location = FakeLocationService(
      const LocationSuccess(
        latitude: 12.9716,
        longitude: 77.5946,
        accuracyMetres: 5,
        isMocked: true,
      ),
    );
    now = DateTime.utc(2026, 12, 30, 4); // 09:30 in Kolkata
    // Airplane mode: requests fail before they reach the server.
    server.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => network.online
            ? handler.next(options)
            : handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.connectionError,
                ),
              ),
      ),
    );
  });

  Future<void> openApp(WidgetTester tester, {List<Override>? overrides}) async {
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides:
            overrides ??
            [
              databaseProvider.overrideWithValue(database.db),
              dioProvider.overrideWithValue(server.dio),
              networkMonitorProvider.overrideWithValue(network),
              locationServiceProvider.overrideWithValue(location),
              nowProvider.overrideWithValue(() => now),
            ],
        child: const MyApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 2)); // splash screen
  }

  Future<void> closeApp(WidgetTester tester) async {
    // Let requests that are still running finish.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpWidget(const SizedBox());
    // Dio closes idle connections after three seconds.
    await tester.pump(const Duration(seconds: 4));
  }

  /// Lets real HTTP and database work finish until [finder] matches.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    fail('Timed out waiting for $finder');
  }

  testWidgets('online check-in, offline check-out, restart, reconnect', (
    tester,
  ) async {
    // 1. Dashboard loading.
    await openApp(tester);
    await waitFor(tester, find.text('Asha Menon'));
    expect(find.text('Not Checked In'), findsOneWidget);
    await tester.longPress(find.text('Asha Menon'));
    await tester.pumpAndSettle();
    expect(find.text('Reviewer tools'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 2. Online check-in, with a double tap.
    final checkIn = findButton('Check In');
    await tester.tap(checkIn);
    await tester.tap(checkIn, warnIfMissed: false);
    await waitFor(tester, findButton('Check Out'));
    await waitFor(tester, find.text('All attendance is synced'));
    expect(findStatus('Checked In'), findsOneWidget);
    // An online check-in already shows its result on the page.
    expect(find.byType(SnackBar), findsNothing);
    expect(await tester.runAsync(server.acceptedIds), hasLength(1));

    // 3. Offline check-out.
    network.change(false);
    now = DateTime.utc(2026, 12, 30, 12, 30);
    await tester.pump();
    await tester.tap(findButton('Check Out'));
    await waitFor(tester, findStatus('Checked Out'));
    expect(find.textContaining('You are offline.'), findsOneWidget);
    expect(find.text('1 event waiting to sync'), findsOneWidget);

    // 4. Restart, still offline: close everything and reopen the same file.
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(database.reopen);
    await openApp(tester);
    await waitFor(tester, find.text('1 event waiting to sync'));
    expect(findStatus('Checked Out'), findsOneWidget);
    expect(find.text('Pending Sync'), findsWidgets);
    expect(find.text('08:30:00'), findsNWidgets(2));

    // 5. Reconnect: it syncs without any tap.
    network.change(true);
    await waitFor(tester, find.text('All attendance is synced'));
    await waitFor(tester, findStatus('Checked Out'));
    expect(find.text('Pending Sync'), findsNothing);
    final accepted = await tester.runAsync(server.acceptedIds);
    expect(accepted, hasLength(2));
    expect(accepted!.toSet(), hasLength(2));
    await waitFor(tester, find.text('1 event synced.'));

    // "Sync Now" answers even when there is nothing to send.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sync Now'));
    await waitFor(tester, find.text('No attendance is waiting to sync.'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5)); // the message disappears
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    // 6. Leave: validation first, then a request for today.
    await tester.pumpAndSettle(); // the page may still be sliding in
    await tester.tap(find.byTooltip('Leave'));
    await waitFor(tester, find.byTooltip('Apply for leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Apply for leave'));
    await waitFor(tester, find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a leave type.'), findsOneWidget);

    await tester.tap(find.text('Casual (10 days left)'));
    for (final field in ['Start date', 'End date']) {
      await tester.tap(find.text(field));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField), 'Visiting family');
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await waitFor(tester, find.text('Leave request submitted.'));
    await waitFor(tester, find.text('Visiting family'));
    await tester.tap(find.byTooltip('Dashboard'));
    await waitFor(tester, find.text('9 days'));

    await closeApp(tester);
  });

  testWidgets('outside the office explains why and saves nothing', (
    tester,
  ) async {
    location.result = const LocationSuccess(
      latitude: 12.98,
      longitude: 77.5946,
      accuracyMetres: 5,
      isMocked: true,
    );
    await openApp(tester);
    await waitFor(tester, findButton('Check In'));
    await tester.tap(findButton('Check In'));
    await waitFor(tester, find.text('You are outside the office area'));
    expect(find.textContaining('934 m from the office'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Not Checked In'), findsOneWidget);
    expect(await tester.runAsync(server.acceptedIds), isEmpty);

    await closeApp(tester);
  });

  for (final (reason, title, settings) in const [
    (
      LocationFailureReason.permissionDenied,
      'Location permission needed',
      null,
    ),
    (
      LocationFailureReason.permissionDeniedForever,
      'Location permission is blocked',
      'app',
    ),
    (
      LocationFailureReason.serviceDisabled,
      'Location is turned off',
      'location',
    ),
    (LocationFailureReason.unavailable, 'Location unavailable', null),
  ]) {
    testWidgets('${reason.name}: explains it and saves nothing', (
      tester,
    ) async {
      location.result = LocationFailure(reason);
      await openApp(tester);
      await waitFor(tester, findButton('Check In'));
      await tester.tap(findButton('Check In'));
      await waitFor(tester, find.text(title));

      // Settings are offered only where they can fix the problem.
      final openSettings = find.text('Open Settings');
      if (settings == null) {
        expect(openSettings, findsNothing);
        await tester.tap(find.text('Close'));
      } else {
        await tester.tap(openSettings);
      }
      await tester.pumpAndSettle();
      expect(location.openedSettings, [?settings]);
      expect(find.text(title), findsNothing);
      expect(find.text('Not Checked In'), findsOneWidget);
      expect(await tester.runAsync(server.acceptedIds), isEmpty);
      await closeApp(tester);
    });
  }

  testWidgets('wrong server address: fixed in the reviewer tools', (
    tester,
  ) async {
    // Like an ngrok address that is no longer in use.
    final oldTunnel = await tester.runAsync(
      () => HttpServer.bind('127.0.0.1', 0),
    );
    addTearDown(() => oldTunnel!.close(force: true));
    oldTunnel!.listen((request) {
      request.response.statusCode = 404;
      request.response.close();
    });

    // The app's own HTTP client this time, set up as `main` does it.
    await openApp(
      tester,
      overrides: [
        databaseProvider.overrideWithValue(database.db),
        networkMonitorProvider.overrideWithValue(network),
        nowProvider.overrideWithValue(() => now),
        ...devToolsOverrides(
          DevSettings(apiBaseUrl: 'http://127.0.0.1:${oldTunnel.port}'),
        ),
      ],
    );
    await waitFor(tester, find.text('Retry'));
    await tester.pumpAndSettle();

    await tester.longPress(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Dashboard'),
      ),
    );
    await waitFor(tester, find.textContaining('Not connected.'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, server.url);
    await tester.tap(find.text('Save address'));
    await waitFor(tester, find.textContaining('events stored: 0'));
    await tester.tap(find.text('At the office'));
    await tester.pumpAndSettle();
    await tester.pageBack();

    // The dashboard recovered without a tap on Retry.
    await waitFor(tester, find.text('Asha Menon'));
    await tester.pumpAndSettle();
    await tester.tap(findButton('Check In'));
    await waitFor(tester, findStatus('Checked In'));
    await waitFor(tester, find.text('All attendance is synced'));
    expect(await tester.runAsync(server.acceptedIds), hasLength(1));
    await closeApp(tester);
  });
}
