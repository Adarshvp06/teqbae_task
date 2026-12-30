import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';

import '../data/attendance_providers.dart';
import '../data/sync_service.dart';
import 'sync_notice.dart';

class SyncState {
  const SyncState({
    this.hasNetwork = true,
    this.isSyncing = false,
    this.lastResult,
    this.notice,
  });

  final bool hasNetwork;
  final bool isSyncing;

  /// Null until the first sync of this app session has finished.
  final SyncResult? lastResult;

  /// The latest message for the employee. Shown once, when it changes.
  final SyncNotice? notice;

  SyncState copyWith({
    bool? hasNetwork,
    bool? isSyncing,
    SyncResult? lastResult,
    SyncNotice? notice,
  }) => SyncState(
    hasNetwork: hasNetwork ?? this.hasNetwork,
    isSyncing: isSyncing ?? this.isSyncing,
    lastResult: lastResult ?? this.lastResult,
    notice: notice ?? this.notice,
  );
}

/// Decides when to sync: on app start, on resume, when the network returns,
/// when asked, and again after a delay if the last attempt failed.
class SyncController extends Notifier<SyncState> {
  /// The network is often reported as back slightly before it works, so the
  /// first retry is quick. The last delay repeats.
  static const retryDelays = [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  Timer? _retryTimer;
  int _failures = 0;
  SyncResult? _announced;

  @override
  SyncState build() {
    final subscription = ref
        .watch(networkMonitorProvider)
        .onChanged
        .listen(_onNetworkChanged);
    final lifecycle = AppLifecycleListener(onResume: _checkNetwork);
    ref.onDispose(() {
      _retryTimer?.cancel();
      subscription.cancel();
      lifecycle.dispose();
    });

    Future.microtask(_checkNetwork);
    return const SyncState();
  }

  /// The "Sync Now" button. Always reports the outcome.
  Future<void> syncNow() async {
    final result = await sync();
    _announce(noticeFor(result, isManual: true));
  }

  /// Started by the app itself, for example when the network returns.
  Future<void> _autoSync() async {
    final result = await sync();
    // Syncs that overlap share one result, which needs only one message.
    if (identical(result, _announced)) return;
    _announced = result;
    _announce(noticeFor(result, isManual: false));
  }

  void _announce(SyncNotice? notice) {
    if (ref.mounted && notice != null) state = state.copyWith(notice: notice);
  }

  /// Syncs without a message, for actions that already show their result.
  /// Always tries, even if the phone reports no network.
  Future<SyncResult> sync() async {
    _retryTimer?.cancel();
    state = state.copyWith(isSyncing: true);

    SyncResult result;
    try {
      result = await ref.read(syncServiceProvider).sync();
    } catch (e) {
      result = SyncResult(error: CustomException.fromError(e));
    }
    if (!ref.mounted) return result;

    state = state.copyWith(isSyncing: false, lastResult: result);
    if (result.error == null) {
      _failures = 0;
    } else {
      _scheduleRetry();
    }
    return result;
  }

  Future<void> _checkNetwork() async {
    if (!ref.mounted) return;
    final hasNetwork = await ref.read(networkMonitorProvider).hasNetwork();
    if (ref.mounted) _onNetworkChanged(hasNetwork);
  }

  void _onNetworkChanged(bool hasNetwork) {
    state = state.copyWith(hasNetwork: hasNetwork);
    if (hasNetwork) {
      unawaited(_autoSync());
    } else {
      // No point retrying now. The network returning starts the next sync.
      _retryTimer?.cancel();
    }
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    if (!state.hasNetwork) return;
    final index = _failures.clamp(0, retryDelays.length - 1);
    _failures++;
    _retryTimer = Timer(retryDelays[index], _autoSync);
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);
