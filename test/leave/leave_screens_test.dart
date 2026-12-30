import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/new_id_provider.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/dashboard/data/dashboard_repository.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';
import 'package:teqbae_task/features/leave/data/leave_repository.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';
import 'package:teqbae_task/features/leave/domain/leave_data.dart';
import 'package:teqbae_task/features/leave/domain/leave_draft.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';
import 'package:teqbae_task/features/leave/presentation/leave_form_screen.dart';
import 'package:teqbae_task/features/leave/presentation/leave_screen.dart';

import '../dashboard/dashboard_screen_test.dart'
    show FakeDashboardRepository, dataWith;
import '../fakes.dart';

const _timeout = CustomException(
  message: 'Request timed out. Please try again.',
  type: ExceptionType.timeout,
);

class FakeLeaveRepository implements LeaveRepository {
  bool isLoaded = true;
  List<LeaveRequest> requests = [];
  Future<void> Function() onRefresh = () async {};
  Future<void> Function(LeaveDraft draft, String id) onSubmit = (_, _) async {};
  final submitted = <(LeaveDraft, String)>[];

  @override
  Future<LeaveData?> load({CustomException? refreshError}) async => !isLoaded
      ? null
      : LeaveData(
          employee: const Employee(
            id: 'EMP-1042',
            name: 'Asha Menon',
            department: 'Product Engineering',
          ),
          clock: CompanyClock(
            'Asia/Kolkata',
            now: () => DateTime.utc(2026, 12, 30, 4),
          ),
          balance: const LeaveBalance({
            LeaveType.casual: 10,
            LeaveType.sick: 1,
          }),
          requests: requests,
          updatedAt: DateTime.utc(2026, 12, 30, 4),
          refreshError: refreshError,
        );

  @override
  Future<void> refresh() => onRefresh();

  @override
  Future<void> submit(LeaveDraft draft, {required String requestId}) {
    submitted.add((draft, requestId));
    return onSubmit(draft, requestId);
  }

  @override
  Future<LeaveBalance?> cachedBalance() async => null;
}

LeaveRequest leaveOn(int from, int to, LeaveStatus status, {String? id}) =>
    LeaveRequest(
      requestId: id ?? 'r$from',
      type: LeaveType.casual,
      startDate: CalendarDate(2027, 1, from),
      endDate: CalendarDate(2027, 1, to),
      reason: 'Reason for $from January',
      status: status,
    );

void main() {
  late FakeLeaveRepository repository;
  late FakeNetworkMonitor network;

  setUp(() {
    repository = FakeLeaveRepository();
    network = FakeNetworkMonitor();
  });

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(400, 1400),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var ids = 0;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          leaveRepositoryProvider.overrideWithValue(repository),
          dashboardRepositoryProvider.overrideWithValue(
            FakeDashboardRepository()..saved = dataWith(),
          ),
          syncServiceProvider.overrideWithValue(FakeSyncService()),
          networkMonitorProvider.overrideWithValue(network),
          newIdProvider.overrideWithValue(() => 'id-${++ids}'),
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

  group('list', () {
    testWidgets('shows all three statuses', (tester) async {
      repository.requests = [
        leaveOn(20, 20, LeaveStatus.pending),
        leaveOn(10, 11, LeaveStatus.approved),
        leaveOn(5, 5, LeaveStatus.rejected),
      ];
      await show(tester, const LeaveScreen());
      for (final text in ['Pending', 'Approved', 'Rejected']) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.text('Asha Menon'), findsNWidgets(3));
      expect(find.text('2 days'), findsOneWidget);
      expect(find.text('1 day'), findsNWidgets(2));
    });

    testWidgets('search filters by what is on the card', (tester) async {
      repository.requests = [
        leaveOn(20, 20, LeaveStatus.pending),
        leaveOn(10, 11, LeaveStatus.approved),
      ];
      await show(tester, const LeaveScreen());

      for (final query in ['APPROVED', '11 jan', 'casual  reason for 10']) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pump();
        expect(find.text('Approved'), findsOneWidget, reason: query);
        expect(find.text('Pending'), findsNothing, reason: query);
      }

      await tester.enterText(find.byType(TextField), 'nothing like this');
      await tester.pump();
      expect(find.text('No matching requests'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
    });

    testWidgets('offline keeps showing saved requests', (tester) async {
      network.online = false;
      repository
        ..requests = [leaveOn(10, 11, LeaveStatus.approved)]
        ..onRefresh = () async => throw _timeout;
      await show(tester, const LeaveScreen());
      await tester.pumpAndSettle();
      expect(find.text('Approved'), findsOneWidget);
      expect(find.textContaining('You are offline.'), findsOneWidget);
    });

    testWidgets('has an empty state', (tester) async {
      await show(tester, const LeaveScreen());
      expect(find.text('No leave requests'), findsOneWidget);
    });

    testWidgets('first load fails, then Retry recovers', (tester) async {
      repository
        ..isLoaded = false
        ..onRefresh = () async => throw _timeout;
      await show(tester, const LeaveScreen());
      expect(find.text('Request timed out. Please try again.'), findsOneWidget);
      expect(find.byTooltip('Apply for leave'), findsNothing);

      repository
        ..isLoaded = true
        ..onRefresh = () async {};
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No leave requests'), findsOneWidget);
    });
  });

  group('form', () {
    /// Opens the form from a page below it, so that closing can be seen.
    Future<void> openForm(WidgetTester tester) async {
      await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<bool>(builder: (_) => const LeaveFormScreen()),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    /// Picks a day in January 2027. The calendar opens on December 2026.
    Future<void> pickJanuary(WidgetTester tester, String field, int day) async {
      await tester.tap(find.text(field));
      await tester.pumpAndSettle();
      if (find.text('December 2026').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('$day').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    Future<void> fill(WidgetTester tester, {int start = 4, int end = 5}) async {
      await tester.tap(find.textContaining('Casual'));
      await pickJanuary(tester, 'Start date', start);
      await pickJanuary(tester, 'End date', end);
      await tester.enterText(find.byType(TextField), 'Visiting family');
      await tester.pump();
    }

    Future<void> tapSubmit(WidgetTester tester) async {
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
    }

    final formTitle = find.widgetWithText(AppBar, 'Apply for leave');

    testWidgets('an empty form shows every error and sends nothing', (
      tester,
    ) async {
      await openForm(tester);
      await tapSubmit(tester);
      expect(find.text('Choose a leave type.'), findsOneWidget);
      expect(find.text('Choose a start date.'), findsOneWidget);
      expect(find.text('Choose an end date.'), findsOneWidget);
      expect(find.textContaining('Enter at least 10'), findsOneWidget);
      expect(repository.submitted, isEmpty);

      await tester.enterText(find.byType(TextField), 'V');
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter at least 10'), findsNothing);
    });

    testWidgets('overlapping dates are refused before sending', (tester) async {
      repository.requests = [leaveOn(5, 6, LeaveStatus.pending)];
      await openForm(tester);
      await fill(tester);
      await tapSubmit(tester);
      expect(find.textContaining('overlap'), findsOneWidget);
      expect(repository.submitted, isEmpty);
    });

    testWidgets('a valid form is sent once and closes', (tester) async {
      final answer = Completer<void>();
      repository.onSubmit = (_, _) => answer.future;
      await openForm(tester);
      await fill(tester);
      expect(find.textContaining('Total: 2 days'), findsOneWidget);

      await tester.tap(find.text('Submit'));
      await tester.tap(find.text('Submit'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('Submitting…'), findsOneWidget);
      expect(formTitle, findsOneWidget);

      answer.complete();
      await tester.pumpAndSettle();
      expect(formTitle, findsNothing);
      final (draft, _) = repository.submitted.single;
      expect('${draft.startDate} ${draft.endDate}', '2027-01-04 2027-01-05');
      expect(draft.reason, 'Visiting family');
    });

    testWidgets('a server error appears on its field and keeps the input', (
      tester,
    ) async {
      var refreshes = 0;
      repository
        ..onRefresh = () async {
          refreshes++;
        }
        ..onSubmit = (_, _) async => throw const CustomException(
          message: 'Blocked by policy.',
          type: ExceptionType.validation,
          statusCode: 422,
          code: 'LEAVE_POLICY_BLOCKED',
          fieldErrors: {'startDate': 'Blocked by policy.'},
        );
      await openForm(tester);
      await fill(tester);
      final before = refreshes;
      await tapSubmit(tester);

      expect(find.text('Blocked by policy.'), findsOneWidget);
      expect(find.text('Visiting family'), findsOneWidget);
      expect(find.text('Mon, 4 Jan 2027'), findsOneWidget);
      expect(refreshes, before + 1, reason: 'saved data was out of date');
    });

    testWidgets('a retry keeps its ID, and changed content gets a new one', (
      tester,
    ) async {
      repository.onSubmit = (_, _) async => throw _timeout;
      await openForm(tester);
      await fill(tester);
      await tapSubmit(tester);
      expect(find.textContaining('will not be sent twice'), findsOneWidget);

      await tapSubmit(tester);
      await tester.enterText(find.byType(TextField), 'Another good reason');
      await tapSubmit(tester);

      expect(repository.submitted.map((s) => s.$2), ['id-1', 'id-1', 'id-2']);
    });

    testWidgets('any unclear outcome says so and allows a safe retry', (
      tester,
    ) async {
      await openForm(tester);
      await fill(tester);
      for (final error in const [
        CustomException(message: 'No server.', type: ExceptionType.network),
        CustomException(
          message: 'Server problem.',
          type: ExceptionType.server,
          statusCode: 500,
          code: 'SERVER_ERROR',
        ),
      ]) {
        repository.onSubmit = (_, _) async => throw error;
        await tapSubmit(tester);
        expect(find.textContaining(error.message), findsOneWidget);
        expect(find.textContaining('will not be sent twice'), findsOneWidget);
        expect(find.text('Visiting family'), findsOneWidget);
      }
      expect(repository.submitted.map((s) => s.$2).toSet(), {'id-1'});
    });

    testWidgets('a refusal without a field is shown above the button', (
      tester,
    ) async {
      repository.onSubmit = (_, _) async => throw const CustomException(
        message: 'Leave is closed this week.',
        type: ExceptionType.validation,
        statusCode: 422,
        code: 'LEAVE_CLOSED',
      );
      await openForm(tester);
      await fill(tester);
      await tapSubmit(tester);
      expect(find.text('Leave is closed this week.'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
    });

    testWidgets('a timed-out request that did arrive counts as sent', (
      tester,
    ) async {
      repository.onSubmit = (_, id) async {
        repository.requests = [leaveOn(4, 5, LeaveStatus.pending, id: id)];
        throw _timeout;
      };
      await openForm(tester);
      await fill(tester);
      await tapSubmit(tester);
      expect(formTitle, findsOneWidget);

      network.change(true); // a sync refreshes the list
      await tester.pumpAndSettle();
      await tapSubmit(tester);
      expect(find.textContaining('overlap'), findsNothing);
      expect(formTitle, findsNothing);
      expect(repository.submitted, hasLength(1));
    });

    testWidgets('after submitting, waits for a running download and repeats', (
      tester,
    ) async {
      final running = Completer<void>();
      var refreshes = 0;
      repository.onRefresh = () {
        refreshes++;
        return running.future;
      };
      await openForm(tester);
      await fill(tester);
      await tapSubmit(tester);
      expect(refreshes, 1);

      running.complete();
      await tester.pumpAndSettle();
      expect(refreshes, 2);
    });

    for (final (name, size, keyboard) in [
      ('a phone', const Size(400, 800), 300.0),
      ('a small phone', const Size(320, 568), 260.0),
    ]) {
      testWidgets('the keyboard does not cover Submit on $name', (
        tester,
      ) async {
        await show(tester, const LeaveFormScreen(), size: size);
        await tester.ensureVisible(find.byType(TextField));
        await tester.showKeyboard(find.byType(TextField));
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Short');
        await tester.pumpAndSettle();

        final keyboardTop = size.height - keyboard;
        final submit = tester.getRect(find.byType(FilledButton));
        expect(submit.bottom, lessThanOrEqualTo(keyboardTop));
        // What is being typed is visible too, above the button.
        final typed = tester.getRect(find.byType(EditableText));
        expect(typed.top, greaterThanOrEqualTo(kToolbarHeight));
        expect(typed.top + 20, lessThan(submit.top));

        // One tap submits, without closing the keyboard first.
        await tester.tap(find.text('Submit'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a leave type.'), findsOneWidget);
      });
    }

    testWidgets('the form still works in landscape with the keyboard', (
      tester,
    ) async {
      await show(tester, const LeaveFormScreen(), size: const Size(640, 360));
      await tester.scrollUntilVisible(
        find.byType(TextField),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Visiting family');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Visiting family'), findsOneWidget);
    });

    testWidgets('the selected leave type can be read', (tester) async {
      await show(tester, const LeaveFormScreen());
      await tester.tap(find.text('Casual (10 days left)'));
      await tester.pumpAndSettle();
      final label = tester.renderObject<RenderParagraph>(
        find.text('Casual (10 days left)'),
      );
      expect(label.text.style?.color, Colors.white);
      final chip = tester.widget<Ink>(
        find
            .descendant(
              of: find.byType(ChoiceChip).first,
              matching: find.byType(Ink),
            )
            .first,
      );
      expect(
        (chip.decoration! as ShapeDecoration).color,
        AppColors.primaryColor,
      );
    });

    testWidgets('submitting needs a connection', (tester) async {
      network.online = false;
      await openForm(tester);
      expect(find.textContaining('Connect to the internet'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, 'Submit');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);

      network.change(true);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    });
  });

  testWidgets('empty state fits a small phone with large text', (tester) async {
    await show(
      tester,
      const LeaveScreen(),
      size: const Size(320, 1400),
      textScale: 2,
    );
    expect(find.text('No leave requests'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(320, 568), 2.0),
    ('landscape', const Size(812, 375), 1.0),
    ('tablet', const Size(1024, 1366), 1.0),
  ]) {
    for (final screen in const [LeaveScreen(), LeaveFormScreen()]) {
      testWidgets('${screen.runtimeType} fits a $name', (tester) async {
        network.online = false;
        repository.requests = [
          leaveOn(10, 11, LeaveStatus.approved),
          leaveOn(5, 5, LeaveStatus.rejected),
        ];
        await show(tester, screen, size: size, textScale: scale);
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pump();
        await tester.drag(find.byType(ListView), const Offset(0, -4000));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
