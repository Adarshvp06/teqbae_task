/// Startup options. The app receives office and timezone from `/employee/me`,
/// so changing them here needs no change in the app.
class MockServerConfig {
  const MockServerConfig({
    this.officeLatitude = 12.9716,
    this.officeLongitude = 77.5946,
    this.radiusMetres = 200,
    this.timezone = 'Asia/Kolkata',
    this.adminKey,
    this.slowDelay = const Duration(seconds: 3),
    this.timeoutDelay = const Duration(seconds: 15),
  });

  final double officeLatitude;
  final double officeLongitude;

  /// For the first employee, and for new ones added without a range.
  final double radiusMetres;

  /// IANA name, e.g. `Asia/Kolkata`.
  final String timezone;

  /// Needed for the HR endpoints. Null creates a random one at startup, so no
  /// key is ever stored in the source code.
  final String? adminKey;

  /// Delay for the `slow` scenario: shorter than the app's 10 s timeout.
  final Duration slowDelay;

  /// Delay for the timeout scenarios: longer than the app's 10 s timeout.
  final Duration timeoutDelay;
}
