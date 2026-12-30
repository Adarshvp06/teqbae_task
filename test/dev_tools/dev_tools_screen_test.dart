import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/dev_tools/data/dev_settings_controller.dart';
import 'package:teqbae_task/features/dev_tools/data/mock_server_api.dart';
import 'package:teqbae_task/features/dev_tools/domain/dev_settings.dart';
import 'package:teqbae_task/features/dev_tools/presentation/dev_tools_screen.dart';

import '../fakes.dart';

class FakeMockServerApi implements MockServerApi {
  bool isConnected = true;
  final calls = <String>[];
  MockScenario scenario = MockScenario.success;

  @override
  Future<MockServerState> state() async => isConnected
      ? MockServerState(scenario: scenario, attendanceEvents: 2)
      : throw const CustomException(
          message: 'Request timed out.',
          type: ExceptionType.timeout,
        );

  @override
  Future<void> setScenario(
    MockScenario scenario, {
    required bool onlyNextSubmission,
  }) async {
    calls.add('${scenario.id} $onlyNextSubmission');
    this.scenario = scenario;
  }

  @override
  Future<void> reset() async => calls.add('reset');
}

/// Keeps settings in memory only.
class FakeDevSettings extends DevSettingsController {
  FakeDevSettings(super.initial);

  @override
  Future<void> setApiBaseUrl(String? url) async =>
      state = DevSettings(apiBaseUrl: url, locationMode: state.locationMode);
}

void main() {
  late FakeMockServerApi api;
  late FakeSyncService sync;
  setUp(() {
    api = FakeMockServerApi();
    sync = FakeSyncService();
  });

  Future<ProviderContainer> show(
    WidgetTester tester, {
    Size size = const Size(400, 1600),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          devSettingsProvider.overrideWith(
            () => FakeDevSettings(
              const DevSettings(locationMode: LocationMode.custom),
            ),
          ),
          mockServerApiProvider.overrideWithValue(api),
          syncServiceProvider.overrideWithValue(sync),
          networkMonitorProvider.overrideWithValue(
            FakeNetworkMonitor(online: false),
          ),
        ],
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          builder: (_, _) =>
              MaterialApp(theme: AppTheme.light, home: const DevToolsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(DevToolsScreen)),
    );
  }

  testWidgets('saves a valid address and syncs with it', (tester) async {
    final container = await show(tester);
    final field = find.byType(TextField).first;

    await tester.enterText(field, 'example.com');
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();
    expect(find.textContaining('starts with http://'), findsOneWidget);
    expect(container.read(devSettingsProvider).apiBaseUrl, isNull);

    await tester.enterText(field, 'https://example.com/');
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();
    expect(
      container.read(devSettingsProvider).apiBaseUrl,
      'https://example.com',
    );
    expect(sync.calls, 1);
  });

  testWidgets('selects a scenario and resets the server', (tester) async {
    await show(tester);
    expect(find.textContaining('events stored: 2'), findsOneWidget);

    await tester.tap(find.text('Timeout, but saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.tap(find.text('Slow (3 s)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset server data'));
    await tester.pumpAndSettle();
    expect(api.calls, ['timeout_after_commit true', 'slow false', 'reset']);
    expect(sync.calls, 1);
  });

  testWidgets('without a server it says so and disables its controls', (
    tester,
  ) async {
    api.isConnected = false;
    await show(tester);
    expect(find.textContaining('Not connected.'), findsOneWidget);
    await tester.tap(find.text('Slow (3 s)'));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);
  });

  testWidgets('refuses impossible coordinates', (tester) async {
    await show(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Latitude'), '95');
    await tester.tap(find.text('Save location'));
    await tester.pumpAndSettle();
    expect(find.text('Enter -90 to 90.'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(320, 568), 2.0),
    ('landscape', const Size(812, 375), 1.0),
  ]) {
    testWidgets('fits a $name', (tester) async {
      await show(tester, size: size, textScale: scale);
      for (final distance in [-300.0, -4000.0]) {
        await tester.drag(find.byType(ListView), Offset(0, distance));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
