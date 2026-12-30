import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import '../domain/attendance_event.dart';
import '../domain/attendance_rules.dart';
import 'attendance_store.dart';

/// The office and timezone have never been downloaded.
class WorkspaceNotLoadedException implements Exception {
  const WorkspaceNotLoadedException();
}

class LocationFailedException implements Exception {
  const LocationFailedException(this.reason);

  final LocationFailureReason reason;
}

class OutsideOfficeException implements Exception {
  const OutsideOfficeException({
    required this.distanceMetres,
    required this.radiusMetres,
    required this.accuracyMetres,
  });

  final double distanceMetres;
  final double radiusMetres;

  /// How far off the measured location may be.
  final double accuracyMetres;
}

/// Turns a tap into a saved event. It never uses the network, so it works the
/// same online and offline. Sending is the job of `SyncService`.
class AttendanceRecorder {
  const AttendanceRecorder({
    required AttendanceStore store,
    required WorkspaceRepository workspaces,
    required LocationService location,
    required DateTime Function() now,
    required String Function() newId,
  }) : _store = store,
       _workspaces = workspaces,
       _location = location,
       _now = now,
       _newId = newId;

  final AttendanceStore _store;
  final WorkspaceRepository _workspaces;
  final LocationService _location;
  final DateTime Function() _now;
  final String Function() _newId;

  /// Throws one of the exceptions above, or [AttendanceRuleException].
  Future<AttendanceEvent> record(AttendanceType type) async {
    // The time of the tap. A GPS fix can take several seconds.
    final occurredAt = _now().toUtc();

    final workspace = (await _workspaces.cached())?.workspace;
    if (workspace == null) throw const WorkspaceNotLoadedException();
    final date = CompanyClock(workspace.companyTimezone).dateOf(occurredAt);

    // A quick check before starting GPS. The store repeats it when saving.
    final violation = checkAttendanceRules(
      day: await _store.day(date),
      type: type,
      occurredAt: occurredAt,
    );
    if (violation != null) throw AttendanceRuleException(violation);

    final location = switch (await _location.getCurrentLocation()) {
      final LocationSuccess success => success,
      LocationFailure(:final reason) => throw LocationFailedException(reason),
    };
    final office = workspace.office;
    if (!office.permits(location.latitude, location.longitude)) {
      throw OutsideOfficeException(
        distanceMetres: office.distanceTo(
          location.latitude,
          location.longitude,
        ),
        radiusMetres: office.radiusMetres,
        accuracyMetres: location.accuracyMetres,
      );
    }

    final event = AttendanceEvent(
      eventId: _newId(),
      type: type,
      companyDate: date,
      occurredAt: occurredAt,
      latitude: location.latitude,
      longitude: location.longitude,
      accuracyMetres: location.accuracyMetres,
      isMocked: location.isMocked,
    );
    await _store.addPending(event);
    return event;
  }
}
