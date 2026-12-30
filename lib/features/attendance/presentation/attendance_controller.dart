import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/features/dashboard/presentation/dashboard_controller.dart';

import '../data/attendance_providers.dart';
import '../domain/attendance_event.dart';
import 'attendance_failure.dart';
import 'sync_controller.dart';

/// Handles the check-in and check-out button. The state is true while a tap is
/// being processed, and further taps are then ignored.
class AttendanceController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Returns null if the event was saved. It is then sent in the background.
  Future<AttendanceFailure?> record(AttendanceType type) async {
    if (state) return null;
    state = true;
    try {
      await ref.read(attendanceRecorderProvider).record(type);
      if (!ref.mounted) return null;
      await ref.read(dashboardControllerProvider.notifier).reload();
      if (ref.mounted) {
        unawaited(ref.read(syncControllerProvider.notifier).sync());
      }
      return null;
    } catch (e) {
      return AttendanceFailure.from(e);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final attendanceControllerProvider =
    NotifierProvider<AttendanceController, bool>(AttendanceController.new);
