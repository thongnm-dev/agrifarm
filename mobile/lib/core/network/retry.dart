import 'api_exception.dart';

/// Số lần provider tự thử lại. Mặc định của Riverpod là 10 lần (khoảng 45 giây vòng xoay trước khi
/// người dùng thấy lỗi). Ở đây thử lại nhanh cho trục trặc thoáng qua rồi báo lỗi kèm nút "Thử lại".
Duration? appRetry(int retryCount, Object error) {
  final max = switch (error) {
    ApiException(isNetwork: true) => 1,
    ApiException(statusCode: final s?) when s >= 500 => 2,
    // Lỗi nghiệp vụ (không có quyền, không tìm thấy) thử lại vẫn vậy.
    ApiException() => 0,
    Error() => 0,
    _ => 2,
  };
  return retryCount >= max ? null : Duration(milliseconds: 400 * (retryCount + 1));
}
