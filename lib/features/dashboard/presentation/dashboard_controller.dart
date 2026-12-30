import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';

import '../data/dashboard_repository.dart';
import '../domain/dashboard_data.dart';

/// Shows saved data straight away and then updates it from the server. A
/// failed update keeps the saved data. An error appears only when nothing has
/// been saved yet.
class DashboardController extends AsyncNotifier<DashboardData> {
  Future<void>? _refreshing;

  DashboardRepository get _repository => ref.read(dashboardRepositoryProvider);

  @override
  Future<DashboardData> build() async {
    ref.listen(syncControllerProvider, (previous, next) {
      final finished = (previous?.isSyncing ?? false) && !next.isSyncing;
      if (finished) _onSyncFinished(succeeded: next.lastResult?.error == null);
    });

    // Moves on to the new day if the app stays open past company midnight.
    final timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final data = state.value;
      if (data != null && data.clock.today != data.today.date) reload();
    });
    ref.onDispose(timer.cancel);

    final repository = ref.watch(dashboardRepositoryProvider);
    final saved = await repository.load();
    if (saved != null) {
      unawaited(Future.microtask(refresh));
      return saved;
    }
    await repository.refresh();
    return (await repository.load())!;
  }

  /// Downloads the latest data. Calls made while one is running share it.
  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  /// Reads the database again, without using the network.
  Future<void> reload() => _show(state.value?.refreshError);

  Future<void> _refresh() async {
    if (!ref.mounted) return;
    CustomException? error;
    try {
      await _repository.refresh();
    } catch (e) {
      error = CustomException.fromError(e);
    }
    await _show(error);
  }

  Future<void> _show(CustomException? refreshError) async {
    if (!ref.mounted) return;
    final DashboardData? data;
    try {
      data = await _repository.load(refreshError: refreshError);
    } catch (e, stackTrace) {
      // Reading the phone's database failed. Keep what is on screen, if any.
      if (ref.mounted && !state.hasValue) state = AsyncError(e, stackTrace);
      return;
    }
    if (ref.mounted && data != null) state = AsyncData(data);
  }

  void _onSyncFinished({required bool succeeded}) {
    if (state.value == null) {
      // The first load failed, but the server can be reached now: try again.
      if (succeeded && state.hasError && !state.isLoading) ref.invalidateSelf();
    } else if (succeeded) {
      // Show the new sync status at once, then fetch the latest data.
      unawaited(reload().then((_) => refresh()));
    } else {
      unawaited(reload());
    }
  }
}

final dashboardControllerProvider =
    AsyncNotifierProvider<DashboardController, DashboardData>(
      DashboardController.new,
    );
