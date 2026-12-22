import 'package:dio/dio.dart';

/// Lỗi từ API, mang mã ổn định và thông báo tiếng Việt của server.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.statusCode, this.details});

  final String code;
  final String message;
  final int? statusCode;
  final Object? details;

  bool get isNetwork => code == 'NETWORK';

  /// Đang dùng app không đăng nhập và tính năng này chỉ có trên máy chủ.
  bool get isGuest => code == guestCode;

  /// Không hỏi được máy chủ: dùng bản lưu trên máy nếu có.
  bool get useLocal => isNetwork || isGuest;

  static const guestCode = 'GUEST';
  static const accountRequired =
      ApiException(guestCode, 'Tính năng này cần tài khoản. Vào Cài đặt để đăng ký hoặc đăng nhập.');
  bool get isConflict => statusCode == 409;

  factory ApiException.fromDio(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      return ApiException(
        err['code'] as String? ?? 'UNKNOWN',
        err['message'] as String? ?? 'Đã có lỗi xảy ra',
        statusCode: e.response?.statusCode,
        details: err['details'],
      );
    }
    if (e.response == null) {
      return const ApiException(
        'NETWORK',
        'Không kết nối được máy chủ. Dữ liệu vẫn được lưu trên máy.',
      );
    }
    return ApiException(
      'HTTP_${e.response?.statusCode}',
      'Đã có lỗi xảy ra, vui lòng thử lại',
      statusCode: e.response?.statusCode,
    );
  }

  @override
  String toString() => message;
}
