import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/core/time/now_provider.dart';
import 'package:teqbae_task/core/utils/new_id_provider.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import 'attendance_api.dart';
import 'attendance_recorder.dart';
import 'attendance_store.dart';
import 'sync_service.dart';

final attendanceStoreProvider = Provider<AttendanceStore>(
  (ref) => AttendanceStore(ref.watch(databaseProvider)),
);

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    AttendanceApi(ref.watch(dioProvider)),
    ref.watch(attendanceStoreProvider),
  ),
);

final attendanceRecorderProvider = Provider<AttendanceRecorder>(
  (ref) => AttendanceRecorder(
    store: ref.watch(attendanceStoreProvider),
    workspaces: ref.watch(workspaceRepositoryProvider),
    location: ref.watch(locationServiceProvider),
    now: ref.watch(nowProvider),
    newId: ref.watch(newIdProvider),
  ),
);
