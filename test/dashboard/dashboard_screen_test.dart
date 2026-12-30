import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/attendance/data/sync_service.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_record.dart';
import 'package:teqbae_task/features/attendance/domain/day_attendance.dart';
import 'package:teqbae_task/features/attendance/presentation/attendance_screen.dart';
import 'package:teqbae_task/features/dashboard/data/dashboard_repository.dart';
import 'package:teqbae_task/features/dashboard/domain/dashboard_data.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';
import 'package:teqbae_task/features/dashboard/presentation/dashboard_screen.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';
import 'package:teqbae_task/features/profile/presentation/profile_screen.dart';

import '../attendance/attendance_helpers.dart';
import '../fakes.dart';

const _serverDown = CustomException(
  message: 'Server error. Please try later.',
  type: ExceptionType.server,
);

class FakeDashboardRepository implements DashboardRepository {
  DashboardData Function(CustomException? refreshError)? saved;
  Future<void> Function() onRefresh = () async {};

  @override
  Future<DashboardData?> load({CustomException? refreshError}) async =>
      saved?.call(refreshError);

  @override
  Future<void> refresh() => onRefresh();
}

DashboardData Function(CustomException?) dataWith({
  AttendanceRecord? server,
  List<AttendanceEvent> pending = const [],
  List<AttendanceEvent> rejected = const [],
  int historyDays = 7,
  DateTime Function()? now,
}) => (refreshError) {
  final day = DayAttendance.merge(date: today, record: server, events: pending);
  return DashboardData(
    workspace: const Workspace(
      employee: Employee(
        id: 'EMP-1042',
        name: 'Asha Menon',
        department: 'Product Engineering',
      ),
      office: Office(
        name: 'HQ',
        latitude: 12.9716,
        longitude: 77.5946,
        radiusMetres: 200,
      ),
      companyTimezone: 'Asia/Kolkata',
    ),
    clock: CompanyClock('Asia/Kolkata', now: now ?? () => at(6, 15)),
    today: day,
    balance: const LeaveBalance({LeaveType.casual: 10, LeaveType.sick: 7}),
    history: [
      if (day.checkInAt != null) day,
      for (var i = 1; i <= historyDays; i++)
        DayAttendance.merge(
          date: today.addDays(-i),
          record: record(
            date: today.addDays(-i),
            checkInAt: at(4 - 24 * i),
            checkOutAt: at(12 - 24 * i),
          ),
        ),
    ],
    pendingEvents: pending,
    rejectedEvents: rejected,
    updatedAt: at(5),
    refreshError: refreshError,
  );
};

void main() {
  late FakeDashboardRepository repository;
  late FakeNetworkMonitor network;
  late FakeSyncService sync;

  setUp(() {
    repository = FakeDashboardRepository();
    network = FakeNetworkMonitor();
    sync = FakeSyncService();
  });

  Future<void> show(
    WidgetTester tester, {
    Widget screen = const DashboardScreen(),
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
          dashboardRepositoryProvider.overrideWithValue(repository),
          networkMonitorProvider.overrideWithValue(network),
          syncServiceProvider.overrideWithValue(sync),
        ],
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          builder: (_, _) => MaterialApp(theme: AppTheme.light, home: screen),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  testWidgets('shows loading, then the data', (tester) async {
    final download = Completer<void>();
    repository.onRefresh = () => download.future;
    await show(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Asha Menon'), findsNothing);

    repository.saved = dataWith();
    download.complete();
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.text('EMP-1042  •  Product Engineering'), findsOneWidget);
    expect(find.text('Not Checked In'), findsOneWidget);
    expect(findButton('Check In'), findsOneWidget);
    expect(find.text('10 days'), findsOneWidget);
    expect(find.text('7 days'), findsOneWidget);
  });

  testWidgets('first load fails: shows the error, Retry recovers', (
    tester,
  ) async {
    repository.onRefresh = () async => throw _serverDown;
    await show(tester);
    expect(find.text('Server error. Please try later.'), findsOneWidget);

    repository
      ..onRefresh = () async {}
      ..saved = dataWith();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon'), findsOneWidget);
  });

  testWidgets('first load fails offline, then recovers on reconnect', (
    tester,
  ) async {
    network.online = false;
    repository.onRefresh = () async => throw _serverDown;
    await show(tester);
    expect(find.text('Retry'), findsOneWidget);

    repository
      ..onRefresh = () async {}
      ..saved = dataWith();
    network.change(true);
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon'), findsOneWidget);
  });

  testWidgets('lists the latest five records, or an empty message', (
    tester,
  ) async {
    repository.saved = dataWith();
    await show(tester);
    expect(find.text('Synced'), findsNWidgets(5));

    repository.saved = dataWith(historyDays: 0);
    network.change(true); // syncs and reloads
    await tester.pumpAndSettle();
    expect(find.textContaining('No attendance yet'), findsOneWidget);
  });

  testWidgets('a pending check-in shows Pending Sync and Sync Now', (
    tester,
  ) async {
    network.online = false;
    repository.saved = dataWith(pending: [event(AttendanceType.checkIn)]);
    await show(tester);

    expect(findStatus('Checked In'), findsOneWidget);
    expect(find.text('Pending Sync'), findsNWidgets(2)); // today, and recent
    expect(find.text('1 event waiting to sync'), findsOneWidget);
    expect(
      find.textContaining('sent when you are back online'),
      findsOneWidget,
    );
    expect(findButton('Check Out'), findsOneWidget);

    expect(sync.calls, 0);
    sync.onSync = () async {
      repository.saved = dataWith(server: record());
      return const SyncResult(synced: 1);
    };
    await tester.tap(find.text('Sync Now'));
    await tester.pumpAndSettle();
    expect(sync.calls, 1);
    expect(find.text('Pending Sync'), findsNothing);
    expect(find.text('All attendance is synced'), findsOneWidget);
  });

  testWidgets('the button is green for check-in and red for check-out', (
    tester,
  ) async {
    Color? colorOf(String label) {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.widgetWithText(FilledButton, label),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color;
    }

    repository.saved = dataWith();
    await show(tester);
    expect(colorOf('Check In'), AppColors.checkIn);

    repository.saved = dataWith(server: record());
    network.change(true); // syncs and reloads
    await tester.pumpAndSettle();
    expect(findButton('Check In'), findsNothing);
    expect(colorOf('Check Out'), AppColors.checkOut);
  });

  testWidgets('a rejected event shows the reason', (tester) async {
    repository.saved = dataWith(
      rejected: [
        AttendanceEvent(
          eventId: 'x',
          type: AttendanceType.checkIn,
          companyDate: today,
          occurredAt: at(4),
          latitude: 0,
          longitude: 0,
          accuracyMetres: 1,
          isMocked: false,
          status: SyncStatus.rejected,
          rejectionCode: 'ATTENDANCE_ALREADY_EXISTS',
          rejectionMessage: 'A check-in already exists.',
        ),
      ],
    );
    await show(tester);
    expect(find.text('Rejected'), findsOneWidget);
    expect(
      find.textContaining('already has a check-in for this day'),
      findsOneWidget,
    );
  });

  testWidgets('offline and failed updates keep the data and say why', (
    tester,
  ) async {
    repository
      ..saved = dataWith()
      ..onRefresh = () async => throw _serverDown;
    await show(tester);
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon'), findsOneWidget);
    // 05:00 UTC is 10:30 in Kolkata.
    expect(
      find.textContaining(
        RegExp(r'Server error.*Showing data from 30 Dec, 10:30\sAM'),
      ),
      findsOneWidget,
    );

    network.change(false);
    await tester.pumpAndSettle();
    expect(find.textContaining('You are offline.'), findsOneWidget);
  });

  testWidgets('a failed sync says why and that attendance is safe', (
    tester,
  ) async {
    repository.saved = dataWith(pending: [event(AttendanceType.checkIn)]);
    sync.onSync = () async => const SyncResult(error: _serverDown);
    await show(tester);
    expect(
      find.text(
        '${_serverDown.message} Your attendance is saved on this phone and '
        'will be sent automatically.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox()); // stops the retry timer
  });

  testWidgets('worked time counts up while checked in', (tester) async {
    var now = at(6, 15);
    repository.saved = dataWith(server: record(), now: () => now);
    await show(tester);
    expect(find.text('02:15:00'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('02:15:01'), findsOneWidget);
  });

  testWidgets('choosing an earlier day shows it, without a check-in button', (
    tester,
  ) async {
    repository.saved = dataWith();
    await show(tester);
    expect(find.text('Today Attendance'), findsOneWidget);
    expect(findButton('Check In'), findsOneWidget);

    await tester.tap(find.text('28').first);
    await tester.pump();
    expect(find.text('Attendance on 28 Dec'), findsOneWidget);
    expect(findStatus('Checked Out'), findsOneWidget);
    expect(findButton('Check In'), findsNothing);

    // Tomorrow cannot be chosen.
    await tester.tap(find.text('31'));
    await tester.pump();
    expect(find.text('Attendance on 28 Dec'), findsOneWidget);

    // An older day, from the calendar. It has no attendance.
    await tester.tap(find.byIcon(Icons.calendar_month_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('15')),
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Attendance on 15 Dec'), findsOneWidget);
    expect(find.text('No record'), findsOneWidget);
  });

  testWidgets('attendance shows one month at a time with its totals', (
    tester,
  ) async {
    // 32 days before 30 December: 29 in December and 3 in November.
    repository.saved = dataWith(historyDays: 32);
    await show(tester, screen: const AttendanceScreen());
    expect(find.text('29 days'), findsOneWidget);
    expect(find.text('232h 00m'), findsOneWidget);
    expect(find.text('Tue, 29 Dec 2026'), findsOneWidget);

    await tester.tap(find.text('Nov 2026'));
    await tester.pump();
    expect(find.text('3 days'), findsOneWidget);
    expect(find.text('24h 00m'), findsOneWidget);
    expect(find.text('Mon, 30 Nov 2026'), findsOneWidget);
    expect(find.text('Tue, 29 Dec 2026'), findsNothing);

    repository.saved = dataWith(historyDays: 0);
    network.change(true); // syncs and reloads
    await tester.pumpAndSettle();
    expect(find.text('No attendance in Nov 2026'), findsOneWidget);
  });

  testWidgets('profile shows the employee and the office', (tester) async {
    repository.saved = dataWith();
    await show(tester, screen: const ProfileScreen());
    for (final text in [
      'Asha Menon',
      'EMP-1042',
      'HQ',
      'Within 200 m of the office',
      'Asia/Kolkata',
      '7 days', // present in December
      '17 days', // 10 casual and 7 sick
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('after midnight the open app moves to the new day', (
    tester,
  ) async {
    var now = at(18, 29); // 23:59 in Kolkata
    var loads = 0;
    repository.saved = (error) {
      loads++;
      return dataWith(now: () => now)(error);
    };
    await show(tester);
    await tester.pumpAndSettle();
    final before = loads;
    await tester.pump(const Duration(minutes: 1));
    expect(loads, before);

    now = at(18, 30);
    await tester.pump(const Duration(minutes: 1));
    expect(loads, before + 1);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(320, 568), 2.0),
    ('landscape', const Size(812, 375), 1.0),
    ('tablet', const Size(1024, 1366), 1.0),
  ]) {
    for (final screen in const [
      DashboardScreen(),
      AttendanceScreen(),
      ProfileScreen(),
    ]) {
      testWidgets('${screen.runtimeType} fits a $name', (tester) async {
        repository.saved = dataWith(
          pending: [event(AttendanceType.checkIn)],
          rejected: [
            event(AttendanceType.checkOut, status: SyncStatus.rejected),
          ],
        );
        // An overflow fails the test, so scroll through everything.
        await show(tester, screen: screen, size: size, textScale: scale);
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump();
        await tester.drag(find.byType(ListView), const Offset(0, -4000));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
