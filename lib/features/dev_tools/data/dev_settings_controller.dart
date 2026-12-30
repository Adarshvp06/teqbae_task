import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/config/app_config.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/core/time/now_provider.dart';
import 'package:teqbae_task/features/dashboard/data/workspace_repository.dart';

import '../domain/dev_settings.dart';
import 'simulated_location_service.dart';

const _cacheKey = 'dev_settings';

class DevSettingsController extends Notifier<DevSettings> {
  DevSettingsController([this._initial = const DevSettings()]);

  final DevSettings _initial;

  @override
  DevSettings build() => _initial;

  Future<void> setApiBaseUrl(String? url) => _save(
    DevSettings(
      apiBaseUrl: url,
      locationMode: state.locationMode,
      customLatitude: state.customLatitude,
      customLongitude: state.customLongitude,
    ),
  );

  Future<void> setLocationMode(LocationMode mode) => _save(
    DevSettings(
      apiBaseUrl: state.apiBaseUrl,
      locationMode: mode,
      customLatitude: state.customLatitude,
      customLongitude: state.customLongitude,
    ),
  );

  Future<void> setCustomLocation(double latitude, double longitude) => _save(
    DevSettings(
      apiBaseUrl: state.apiBaseUrl,
      locationMode: LocationMode.custom,
      customLatitude: latitude,
      customLongitude: longitude,
    ),
  );

  Future<void> _save(DevSettings settings) async {
    state = settings;
    await ref
        .read(cacheStoreProvider)
        .save(_cacheKey, settings.toJson(), fetchedAt: ref.read(nowProvider)());
  }
}

final devSettingsProvider =
    NotifierProvider<DevSettingsController, DevSettings>(
      DevSettingsController.new,
    );

/// Unreadable settings are ignored: they must never stop the app from opening.
Future<DevSettings> loadDevSettings(CacheStore cache) async {
  try {
    final saved = await cache.read(_cacheKey);
    return saved == null
        ? const DevSettings()
        : DevSettings.fromJson(saved.json);
  } catch (_) {
    return const DevSettings();
  }
}

/// Connects the tools to the app. `main` adds these in debug builds only, and
/// nothing else in the app knows about them.
List<Override> devToolsOverrides(DevSettings saved) => [
  devSettingsProvider.overrideWith(() => DevSettingsController(saved)),
  apiBaseUrlProvider.overrideWith(
    (ref) =>
        ref.watch(devSettingsProvider.select((s) => s.apiBaseUrl)) ??
        AppConfig.apiBaseUrl,
  ),
  locationServiceProvider.overrideWith(
    (ref) => SimulatedLocationService(
      realGps: GeolocatorLocationService(),
      workspaces: ref.watch(workspaceRepositoryProvider),
      settings: () => ref.read(devSettingsProvider),
    ),
  ),
];
