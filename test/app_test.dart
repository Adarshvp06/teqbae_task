import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';
import 'package:teqbae_task/core/widgets/common_error_widget.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/dashboard/data/dashboard_repository.dart';
import 'package:teqbae_task/features/splashscreen/view/splash_screen.dart';
import 'package:teqbae_task/main.dart';

import 'dashboard/dashboard_screen_test.dart'
    show FakeDashboardRepository, dataWith;
import 'fakes.dart';

void main() {
  testWidgets('opens on the dashboard and switches tabs', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardRepositoryProvider.overrideWithValue(
            FakeDashboardRepository()..saved = dataWith(),
          ),
          syncServiceProvider.overrideWithValue(FakeSyncService()),
          networkMonitorProvider.overrideWithValue(FakeNetworkMonitor()),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pump(splashScreenDelay);
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('View ALL'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle(); // the scroll has to finish first
    await tester.tap(find.text('View ALL'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Attendance'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('View ALL'), findsOneWidget);

    await tester.tap(find.byTooltip('Leave'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Leave Request'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('View ALL'), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('My attendance'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('My attendance'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Attendance'), findsOneWidget);
  });

  for (final (name, size, textScale) in const [
    ('a phone', Size(400, 800), 1.0),
    ('a small phone with large text', Size(320, 568), 2.0),
    ('landscape', Size(640, 360), 1.0),
  ]) {
    testWidgets('the splash screen fits $name, logo in the centre', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ScreenUtilInit(
          minTextAdapt: true,
          designSize: const Size(375, 812),
          builder: (_, _) => ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light,
              home: const SplashScreen(),
            ),
          ),
        ),
      );
      expect(find.text('REBS HRMS'), findsOneWidget);
      // The phone's own launch screen has it in the same place.
      expect(tester.getCenter(find.byType(Image)), size.center(Offset.zero));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(splashScreenDelay); // ends its timer
    });
  }

  testWidgets('error widget Retry calls onRetry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: CommonErrorWidget(
              error: const CustomException(
                message: 'Server down',
                type: ExceptionType.server,
              ),
              onRetry: () => retries++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Server down'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
