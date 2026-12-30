enum LocationMode { realGps, atOffice, outsideOffice, custom }

/// Choices made on the reviewer tools screen. Kept across restarts, so a
/// restart during a demonstration does not undo them.
class DevSettings {
  const DevSettings({
    this.apiBaseUrl,
    this.locationMode = LocationMode.realGps,
    this.customLatitude = 0,
    this.customLongitude = 0,
  });

  factory DevSettings.fromJson(Map<String, dynamic> json) => DevSettings(
    apiBaseUrl: json['apiBaseUrl'] as String?,
    locationMode: LocationMode.values.byName(json['locationMode'] as String),
    customLatitude: (json['customLatitude'] as num).toDouble(),
    customLongitude: (json['customLongitude'] as num).toDouble(),
  );

  /// Null means the address the app was built with.
  final String? apiBaseUrl;
  final LocationMode locationMode;
  final double customLatitude;
  final double customLongitude;

  Map<String, dynamic> toJson() => {
    'apiBaseUrl': apiBaseUrl,
    'locationMode': locationMode.name,
    'customLatitude': customLatitude,
    'customLongitude': customLongitude,
  };
}

/// Returns the cleaned address, or null if it is not a usable one.
String? parseBaseUrl(String input) {
  final text = input.trim().replaceFirst(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || uri.hasQuery || uri.hasFragment) {
    return null;
  }
  return uri.scheme == 'http' || uri.scheme == 'https' ? text : null;
}

/// Returns the number if it lies between -[limit] and [limit].
double? parseCoordinate(String input, {required double limit}) {
  final value = double.tryParse(input.trim());
  return value == null || value.isNaN || value.abs() > limit ? null : value;
}
