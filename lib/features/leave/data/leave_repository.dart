import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/api/api_call.dart';
import 'package:teqbae_task/core/api/api_constants.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/time/now_provider.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import '../domain/leave_balance.dart';
import '../domain/leave_data.dart';
import '../domain/leave_draft.dart';
import '../domain/leave_request.dart';
import 'leave_store.dart';

class LeaveRepository {
  LeaveRepository({
    required Dio dio,
    required WorkspaceRepository workspaces,
    required LeaveStore store,
    required CacheStore cache,
    required DateTime Function() now,
  }) : _dio = dio,
       _workspaces = workspaces,
       _store = store,
       _cache = cache,
       _now = now;

  static const _balanceKey = 'leave_balance';

  final Dio _dio;
  final WorkspaceRepository _workspaces;
  final LeaveStore _store;
  final CacheStore _cache;
  final DateTime Function() _now;

  /// Lets [refresh] notice a submission that finished while it was downloading.
  int _submissions = 0;

  /// Null until the first complete [refresh].
  Future<LeaveData?> load({CustomException? refreshError}) async {
    final workspace = (await _workspaces.cached())?.workspace;
    final balance = await _cache.read(_balanceKey);
    if (workspace == null || balance == null) return null;

    return LeaveData(
      employee: workspace.employee,
      clock: CompanyClock(workspace.companyTimezone, now: _now),
      balance: LeaveBalance.fromJson(balance.json),
      requests: await _store.all(),
      updatedAt: balance.fetchedAt,
      refreshError: refreshError,
    );
  }

  Future<LeaveBalance?> cachedBalance() async {
    final entry = await _cache.read(_balanceKey);
    return entry == null ? null : LeaveBalance.fromJson(entry.json);
  }

  Future<void> refresh() async {
    // The company date comes from the workspace, so leave cannot work without
    // it. Normally the dashboard has already saved it.
    if (await _workspaces.cached() == null) await _workspaces.refresh();

    late LeaveBalance balance;
    late List<LeaveRequest> requests;
    int submissionsBefore;
    do {
      // If a request was submitted meanwhile, this download may be older than
      // the saved data, so do it again.
      submissionsBefore = _submissions;
      balance = await apiCall(
        () => _dio.get(ApiConstants.leaveBalance),
        LeaveBalance.fromJson,
      );
      requests = await apiCall(
        () => _dio.get(ApiConstants.leaveRequests),
        (json) => [
          for (final request in json['requests'] as List)
            LeaveRequest.fromJson(request as Map<String, dynamic>),
        ],
      );
    } while (submissionsBefore != _submissions);

    await _store.replaceAll(requests);
    // Saved last, because it marks the download as complete.
    await _cache.save(_balanceKey, balance.toJson(), fetchedAt: _now());
  }

  /// Sends a request and saves the answer. Repeat it with the same [requestId]
  /// to retry: the server then returns the first result.
  Future<void> submit(LeaveDraft draft, {required String requestId}) async {
    final request = await apiCall(
      () => _dio.post(
        ApiConstants.leaveRequests,
        data: {
          'requestId': requestId,
          'type': draft.type.name,
          'startDate': '${draft.startDate}',
          'endDate': '${draft.endDate}',
          'reason': draft.reason,
        },
      ),
      (json) => LeaveRequest.fromJson(json['request'] as Map<String, dynamic>),
    );
    _submissions++;
    await _store.save(request);
  }
}

final leaveRepositoryProvider = Provider<LeaveRepository>(
  (ref) => LeaveRepository(
    dio: ref.watch(dioProvider),
    workspaces: ref.watch(workspaceRepositoryProvider),
    store: LeaveStore(ref.watch(databaseProvider)),
    cache: ref.watch(cacheStoreProvider),
    now: ref.watch(nowProvider),
  ),
);
