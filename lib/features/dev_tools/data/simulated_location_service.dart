import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import '../domain/dev_settings.dart';

/// Answers with the location chosen in the reviewer tools, or passes the
/// question on to the real GPS.
class SimulatedLocationService implements LocationService {
  const SimulatedLocationService({
    required LocationService realGps,
    required WorkspaceRepository workspaces,
    required DevSettings Function() settings,
  }) : _realGps = realGps,
       _workspaces = workspaces,
       _settings = settings;

  /// About 500 m, as one degree of latitude is roughly 111,195 m.
  static const _outsideOffset = 500 / 111195;

  final LocationService _realGps;
  final WorkspaceRepository _workspaces;
  final DevSettings Function() _settings;

  @override
  Future<LocationResult> getCurrentLocation() async {
    final settings = _settings();
    switch (settings.locationMode) {
      case LocationMode.realGps:
        return _realGps.getCurrentLocation();
      case LocationMode.custom:
        return _at(settings.customLatitude, settings.customLongitude);
      case LocationMode.atOffice:
      case LocationMode.outsideOffice:
        // Read each time, because the server decides where the office is.
        final office = (await _workspaces.cached())?.workspace.office;
        if (office == null) {
          return const LocationFailure(LocationFailureReason.unavailable);
        }
        final offset = settings.locationMode == LocationMode.atOffice
            ? 0
            : _outsideOffset;
        return _at(office.latitude + offset, office.longitude);
    }
  }

  static LocationSuccess _at(double latitude, double longitude) =>
      LocationSuccess(
        latitude: latitude,
        longitude: longitude,
        accuracyMetres: 5,
        isMocked: true,
      );

  @override
  Future<bool> openAppSettings() => _realGps.openAppSettings();

  @override
  Future<bool> openLocationSettings() => _realGps.openLocationSettings();
}
