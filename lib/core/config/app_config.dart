/// Build-time configuration, supplied with `--dart-define`.
class AppConfig {
  AppConfig._();

  /// `10.0.2.2` is how the Android emulator reaches the host computer.
  /// Override it for a real device or an ngrok tunnel:
  /// `flutter run --dart-define=API_BASE_URL=https://example.ngrok-free.app`
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// The one preconfigured employee, as login is outside the assignment. To run
  /// as someone added by HR: `--dart-define=EMPLOYEE_ID=EMP-2`
  static const String employeeId = String.fromEnvironment(
    'EMPLOYEE_ID',
    defaultValue: 'EMP-1042',
  );
}
