import 'dart:math';

/// Great-circle (haversine) distance in metres.
double distanceInMetres({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  const earthRadius = 6371000.0;
  double radians(double degrees) => degrees * pi / 180;

  final latitudeHalf = sin(radians(toLatitude - fromLatitude) / 2);
  final longitudeHalf = sin(radians(toLongitude - fromLongitude) / 2);
  final a =
      latitudeHalf * latitudeHalf +
      cos(radians(fromLatitude)) *
          cos(radians(toLatitude)) *
          longitudeHalf *
          longitudeHalf;
  return 2 * earthRadius * asin(min(1, sqrt(a)));
}
