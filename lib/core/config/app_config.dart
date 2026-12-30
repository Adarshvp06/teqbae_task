enum AppEnv { local, staging, prod }

class AppConfig {
  static late AppEnv _environment;

  static void initialize() {
    const env = String.fromEnvironment('ENV', defaultValue: 'staging');

    switch (env) {
      case 'staging':
        _environment = AppEnv.staging;
        break;
      case 'prod':
        _environment = AppEnv.prod;
        break;
      default:
        _environment = AppEnv.local;
    }
  }

  static AppEnv get environment => _environment;

  static String get baseUrl {
    switch (_environment) {
      case AppEnv.staging:
        return '';
      case AppEnv.prod: 
        return '';
      case AppEnv.local:
        return '';
    }
  }

  static bool get isLocal => _environment == AppEnv.local;
  static bool get isStaging => _environment == AppEnv.staging;
  static bool get isProd => _environment == AppEnv.prod;
  static String get googleMapsApiKey => const String.fromEnvironment('GOOGLE_MAPS_API_KEY');
}
