import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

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
