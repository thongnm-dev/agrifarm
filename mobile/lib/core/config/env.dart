/// Cấu hình build, truyền bằng --dart-define.
abstract final class Env {
  /// Ví dụ: flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  static const appVersion = '0.1.0';
}
