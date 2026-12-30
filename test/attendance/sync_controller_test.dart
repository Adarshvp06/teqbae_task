import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/attendance/data/sync_service.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_notice.dart';

import '../fakes.dart';

const _failed = SyncResult(
  error: CustomException(message: 'Timed out.', type: ExceptionType.timeout),
);

/// `testWidgets` is used for its fake clock, so no test waits for real.
void main() {
  late FakeSyncService service;
  late FakeNetworkMonitor network;
  late ProviderContainer container;

  Future<void> start(WidgetTester tester, {bool online = true}) async {
    service = FakeSyncService();
    network = FakeNetworkMonitor(online: online);
    container = ProviderContainer(
      overrides: [
        syncServiceProvider.overrideWithValue(service),
        networkMonitorProvider.overrideWithValue(network),
      ],
    );
    addTearDown(container.dispose);
    container.listen(syncControllerProvider, (_, _) {});
    await tester.pump();
  }

  SyncState state() => container.read(syncControllerProvider);
  Future<void> syncNow() =>
      container.read(syncControllerProvider.notifier).syncNow();

  testWidgets('syncs on start when online', (tester) async {
    await start(tester);
    expect(service.calls, 1);
  });

  testWidgets('waits while offline, then syncs on reconnect', (tester) async {
    await start(tester, online: false);
    expect(service.calls, 0);
    expect(state().hasNetwork, isFalse);

    network.change(true);
    await tester.pump();
    expect(service.calls, 1);
    expect(state().hasNetwork, isTrue);
  });

  testWidgets('syncs when the app is resumed', (tester) async {
    await start(tester);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(service.calls, 2);
  });

  testWidgets('Sync Now shows progress and tries even offline', (tester) async {
    await start(tester, online: false);
    final answer = Completer<SyncResult>();
    service.onSync = () => answer.future;

    unawaited(syncNow());
    expect(state().isSyncing, isTrue);

    answer.complete(const SyncResult(synced: 1));
    await tester.pump();
    expect(state().isSyncing, isFalse);
    expect(state().lastResult?.synced, 1);
  });

  testWidgets('retries with growing delays, then stops on success', (
    tester,
  ) async {
    await start(tester);
    service
      ..calls = 0
      ..onSync = () async => _failed;
    await syncNow();
    expect(service.calls, 1);

    await tester.pump(const Duration(seconds: 4));
    expect(service.calls, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, 2);
    await tester.pump(const Duration(seconds: 14));
    expect(service.calls, 2);

    service.onSync = () async => const SyncResult();
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, 3);
    await tester.pump(const Duration(minutes: 5));
    expect(service.calls, 3);
  });

  testWidgets('does not keep retrying without a network', (tester) async {
    await start(tester);
    service.onSync = () async => _failed;
    await syncNow();
    service.calls = 0;

    network.change(false);
    await tester.pump(const Duration(minutes: 5));
    expect(service.calls, 0);
  });

  testWidgets('an unexpected error does not leave it stuck', (tester) async {
    await start(tester, online: false);
    service.onSync = () async => throw StateError('database closed');

    await syncNow();
    expect(state().lastResult?.error, isNotNull);
    expect(state().isSyncing, isFalse);
  });

  group('messages', () {
    testWidgets('Sync Now always answers, each time anew', (tester) async {
      await start(tester);
      expect(state().notice, isNull, reason: 'nothing was sent at the start');

      await syncNow();
      final first = state().notice;
      expect(first?.message, 'No attendance is waiting to sync.');
      await syncNow();
      expect(state().notice, isNot(same(first)));
    });

    testWidgets('a reconnect reports sent events, but not an empty sync', (
      tester,
    ) async {
      await start(tester, online: false);
      network.change(true);
      await tester.pump();
      expect(state().notice, isNull);

      service.onSync = () async => const SyncResult(synced: 2);
      network.change(true);
      await tester.pump();
      expect(state().notice?.message, '2 events synced.');
    });

    testWidgets('overlapping syncs give one message', (tester) async {
      await start(tester, online: false);
      final answer = Completer<SyncResult>();
      service.onSync = () => answer.future;
      final notices = <Object?>{};
      container.listen(syncControllerProvider, (_, next) {
        if (next.notice != null) notices.add(next.notice);
      });

      network
        ..change(true)
        ..change(true);
      await tester.pump();
      expect(service.calls, 2);
      answer.complete(const SyncResult(synced: 1));
      await tester.pump();
      expect(notices, hasLength(1));
    });

    testWidgets('retries in the background stay quiet until one works', (
      tester,
    ) async {
      await start(tester, online: false);
      service.onSync = () async => _failed;
      network.change(true);
      await tester.pump(const Duration(seconds: 5));
      expect(state().notice, isNull);

      service.onSync = () async => const SyncResult(synced: 1);
      await tester.pump(const Duration(seconds: 15));
      expect(state().notice?.message, '1 event synced.');
    });

    test('say what failed and that nothing is lost', () {
      String? text(SyncResult result, {bool isManual = true}) =>
          noticeFor(result, isManual: isManual)?.message;
      final error = _failed.error;

      expect(
        text(_failed),
        'Could not sync. Timed out. Your attendance is saved on this phone.',
      );
      expect(
        text(SyncResult(synced: 1, error: error), isManual: false),
        startsWith('1 event synced. The rest could not be sent.'),
      );
      expect(
        text(const SyncResult(synced: 1, rejected: 1), isManual: false),
        '1 event synced. 1 event rejected. See the reason on the Dashboard.',
      );
    });
  });
}
