import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/api/api_call.dart';
import 'package:teqbae_task/core/api/api_constants.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/time/now_provider.dart';

import '../domain/workspace.dart';

/// The employee, office and timezone. Cached because offline check-in needs
/// the office location and the company date.
class WorkspaceRepository {
  const WorkspaceRepository(this._dio, this._cache, this._now);

  static const _cacheKey = 'workspace';

  final Dio _dio;
  final CacheStore _cache;
  final DateTime Function() _now;

  Future<Workspace> refresh() async {
    final workspace = await apiCall(
      () => _dio.get(ApiConstants.employee),
      Workspace.fromJson,
    );
    await _cache.save(_cacheKey, workspace.toJson(), fetchedAt: _now());
    return workspace;
  }

  /// Null until the first successful [refresh].
  Future<({Workspace workspace, DateTime fetchedAt})?> cached() async {
    final entry = await _cache.read(_cacheKey);
    if (entry == null) return null;
    return (
      workspace: Workspace.fromJson(entry.json),
      fetchedAt: entry.fetchedAt,
    );
  }
}

final workspaceRepositoryProvider = Provider<WorkspaceRepository>(
  (ref) => WorkspaceRepository(
    ref.watch(dioProvider),
    ref.watch(cacheStoreProvider),
    ref.watch(nowProvider),
  ),
);
