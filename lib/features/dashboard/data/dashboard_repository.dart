import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/time/now_provider.dart';
import 'package:teqbae_task/features/attendance/data/attendance_providers.dart';
import 'package:teqbae_task/features/attendance/data/attendance_store.dart';
import 'package:teqbae_task/features/attendance/data/sync_service.dart';
import 'package:teqbae_task/features/leave/data/leave_repository.dart';

import '../domain/dashboard_data.dart';
import 'workspace_repository.dart';

/// Screens always read from the database. The network only updates it.
class DashboardRepository {
  const DashboardRepository({
    required WorkspaceRepository workspaces,
    required LeaveRepository leave,
    required AttendanceStore store,
    required SyncService sync,
    required CacheStore cache,
    required DateTime Function() now,
  }) : _workspaces = workspaces,
       _leave = leave,
       _store = store,
       _sync = sync,
       _cache = cache,
       _now = now;

  /// Marks a complete download, so half-loaded data is never shown as if it
  /// were everything.
  static const _refreshedKey = 'dashboard_refreshed';

  /// About two months: what [refresh] downloads.
  static const _historyLimit = 62;

  final WorkspaceRepository _workspaces;
  final LeaveRepository _leave;
  final AttendanceStore _store;
  final SyncService _sync;
  final CacheStore _cache;
  final DateTime Function() _now;

  /// Null until the first complete [refresh].
  Future<DashboardData?> load({CustomException? refreshError}) async {
    final refreshed = await _cache.read(_refreshedKey);
    final workspace = (await _workspaces.cached())?.workspace;
    final balance = await _leave.cachedBalance();
    if (refreshed == null || workspace == null || balance == null) return null;

    final clock = CompanyClock(workspace.companyTimezone, now: _now);
    return DashboardData(
      workspace: workspace,
      clock: clock,
      today: await _store.day(clock.today),
      balance: balance,
      history: await _store.latestDays(limit: _historyLimit),
      pendingEvents: await _store.pendingEvents(),
      rejectedEvents: await _store.rejectedEvents(),
      updatedAt: refreshed.fetchedAt,
      refreshError: refreshError,
    );
  }

  Future<void> refresh() async {
    final workspace = await _workspaces.refresh();
    final today = CompanyClock(workspace.companyTimezone, now: _now).today;
    // Early in a month, the latest records are mostly in the month before.
    final previousMonth = CalendarDate(today.year, today.month, 0);
    await Future.wait([
      _sync.refreshHistory([today.monthKey, previousMonth.monthKey]),
      _leave.refresh(),
    ]);
    await _cache.save(_refreshedKey, const {}, fetchedAt: _now());
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(
    workspaces: ref.watch(workspaceRepositoryProvider),
    leave: ref.watch(leaveRepositoryProvider),
    store: ref.watch(attendanceStoreProvider),
    sync: ref.watch(syncServiceProvider),
    cache: ref.watch(cacheStoreProvider),
    now: ref.watch(nowProvider),
  ),
);
