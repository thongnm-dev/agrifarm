import 'dart:io';

/// Cấu hình build, truyền bằng --dart-define.
abstract final class Env {
  /// Ghi đè khi cần, ví dụ máy thật trong mạng LAN:
  /// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8081/api/v1
  static const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

  /// Cổng API trên máy dev (API_PORT trong deploy/.env).
  static const _apiPort = int.fromEnvironment('API_PORT', defaultValue: 8081);

  /// Mặc định: Android emulator gọi host qua 10.0.2.2, iOS simulator dùng localhost.
  static String get apiBaseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;
    final host = Platform.isAndroid ? '10.0.2.2' : 'localhost';
    return 'http://$host:$_apiPort/api/v1';
  }

  /// Số điện thoại hoặc email hỗ trợ, hiện trong chính sách quyền riêng tư; trống = ẩn.
  static const supportContact = String.fromEnvironment('SUPPORT_CONTACT');

  static const appVersion = '0.1.0';
}
