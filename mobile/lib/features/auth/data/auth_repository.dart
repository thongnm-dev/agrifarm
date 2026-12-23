import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/deletion_preview.dart';

class AuthRepository {
  AuthRepository(this._api, this._storage);

  final ApiClient _api;
  final TokenStorage _storage;

  Future<StoredSession?> currentSession() => _storage.read();

  /// Bắt đầu dùng app không đăng nhập.
  Future<StoredSession> startGuest() async {
    const s = StoredSession.guest();
    await _storage.write(s);
    return s;
  }

  Future<StoredSession> login(String phone, String password) async {
    final res = await _api.post('/auth/login',
        auth: false, body: {'phone': phone, 'password': password});
    return _store(res);
  }

  Future<StoredSession> register({
    required String phone,
    required String password,
    required String fullName,
    required bool privacyConsent,
  }) async {
    final res = await _api.post('/auth/register', auth: false, body: {
      'phone': phone,
      'password': password,
      'full_name': fullName,
      'privacy_consent': privacyConsent,
    });
    return _store(res);
  }

  /// Gửi mã OTP đặt lại mật khẩu. Trả về số giây phải đợi trước khi gửi lại.
  Future<int> requestReset(String phone) async {
    final res = await _api.post('/auth/password/otp', auth: false, body: {'phone': phone});
    return (res['resend_after'] as num?)?.toInt() ?? 60;
  }

  /// Đặt mật khẩu mới bằng mã OTP, đăng nhập luôn.
  Future<StoredSession> resetPassword({required String phone, required String code, required String newPassword}) async {
    final res = await _api.post('/auth/password/reset',
        auth: false, body: {'phone': phone, 'code': code, 'new_password': newPassword});
    return _store(res);
  }

  /// Đổi mật khẩu khi đang đăng nhập. Server đăng xuất các máy khác và cấp phiên mới cho máy này.
  Future<void> changePassword({required String current, required String newPassword}) async {
    await _store(await _api.post('/me/password', body: {'current_password': current, 'new_password': newPassword}));
  }

  Future<DeletionPreview> deletionPreview() async => DeletionPreview.fromJson(await _api.get('/me/deletion'));

  Future<void> deleteAccount(String password) async {
    await _api.post('/me/deletion', body: {'password': password});
    await _storage.clear();
  }

  Future<void> logout() async {
    final s = await _storage.read();
    if (s != null && !s.isGuest) {
      try {
        await _api.post('/auth/logout',
            auth: false, body: {'refresh_token': s.refreshToken});
      } catch (_) {
        // Vẫn xóa phiên trên máy khi không gọi được server.
      }
    }
    await _storage.clear();
  }

  Future<StoredSession> _store(Map<String, dynamic> res) async {
    final user = res['user'] as Map<String, dynamic>;
    final tokens = res['tokens'] as Map<String, dynamic>;
    final s = StoredSession(
      accessToken: tokens['access_token'] as String,
      refreshToken: tokens['refresh_token'] as String,
      userId: user['id'] as String,
      fullName: user['full_name'] as String,
      phone: user['phone'] as String,
    );
    await _storage.write(s);
    return s;
  }
}
