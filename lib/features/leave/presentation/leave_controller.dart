import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';

import '../data/leave_repository.dart';
import '../domain/leave_data.dart';

/// Works like `DashboardController`: saved data first, then the server's.
class LeaveController extends AsyncNotifier<LeaveData> {
  Future<void>? _refreshing;

  LeaveRepository get _repository => ref.read(leaveRepositoryProvider);

  @override
  Future<LeaveData> build() async {
    // A successful sync means the server can be reached again.
    ref.listen(syncControllerProvider, (previous, next) {
      final finished = (previous?.isSyncing ?? false) && !next.isSyncing;
      if (!finished || next.lastResult?.error != null) return;
      if (state.hasValue) {
        unawaited(refresh());
      } else if (state.hasError && !state.isLoading) {
        ref.invalidateSelf();
      }
    });

    final repository = ref.watch(leaveRepositoryProvider);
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

  /// For use after a change on the server. A download that is already running
  /// may have started before the change, so wait for it and start a new one.
  Future<void> refreshAfterChange() async {
    await _refreshing;
    await refresh();
  }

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
    final LeaveData? data;
    try {
      data = await _repository.load(refreshError: refreshError);
    } catch (e, stackTrace) {
      // Reading the phone's database failed. Keep what is on screen, if any.
      if (ref.mounted && !state.hasValue) state = AsyncError(e, stackTrace);
      return;
    }
    if (ref.mounted && data != null) state = AsyncData(data);
  }
}

final leaveControllerProvider =
    AsyncNotifierProvider<LeaveController, LeaveData>(LeaveController.new);
