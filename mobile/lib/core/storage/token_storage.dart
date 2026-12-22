import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.fullName,
    required this.phone,
    this.isGuest = false,
  });

  /// Dùng app không đăng nhập: không có token, dữ liệu chỉ nằm trên máy.
  const StoredSession.guest()
      : accessToken = '',
        refreshToken = '',
        userId = guestUserId,
        fullName = '',
        phone = '',
        isGuest = true;

  static const guestUserId = 'guest';

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String fullName;
  final String phone;
  final bool isGuest;

  StoredSession copyWith({String? accessToken, String? refreshToken}) =>
      StoredSession(
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
        userId: userId,
        fullName: fullName,
        phone: phone,
        isGuest: isGuest,
      );

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'user_id': userId,
        'full_name': fullName,
        'phone': phone,
        if (isGuest) 'guest': true,
      };

  factory StoredSession.fromJson(Map<String, dynamic> j) => StoredSession(
        accessToken: j['access_token'] as String,
        refreshToken: j['refresh_token'] as String,
        userId: j['user_id'] as String,
        fullName: j['full_name'] as String,
        phone: j['phone'] as String,
        isGuest: j['guest'] == true,
      );
}

/// Lưu phiên đăng nhập trong Keychain/Keystore, không lưu trong SQLite.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'agrifarm.session';
  final FlutterSecureStorage _storage;

  Future<StoredSession?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return StoredSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(StoredSession s) =>
      _storage.write(key: _key, value: jsonEncode(s.toJson()));

  Future<void> clear() => _storage.delete(key: _key);
}
