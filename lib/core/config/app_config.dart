/// Compile-time configuration defaults for the LiveTV client.
class AppConfig {
  const AppConfig._();

  static const String appTitle = 'LiveTV';

  /// Default API base URL points to the host machine from an Android emulator.
  /// Override at build time with `--dart-define=API_BASE_URL=https://...`
  /// or at runtime via the in-app Server Settings dialog.
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const int defaultPageSize = 30;
}
