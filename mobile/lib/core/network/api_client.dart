import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Trả lời một request bằng dữ liệu trên máy khi không đăng nhập; null = tính năng cần tài khoản.
typedef GuestHandler = Future<Map<String, dynamic>?> Function(
    String method, String path, Map<String, dynamic> query);

/// HTTP client cho /api/v1: gắn access token và tự làm mới khi hết hạn.
class ApiClient {
  ApiClient({
    required TokenStorage storage,
    required void Function() onSessionExpired,
    GuestHandler? guest,
    Dio? dio,
  })  : _storage = storage, // ignore: prefer_initializing_formals
        _onSessionExpired = onSessionExpired, // ignore: prefer_initializing_formals
        _guest = guest, // ignore: prefer_initializing_formals
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: Env.apiBaseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              headers: {'X-App-Version': Env.appVersion},
            )) {
    _dio.interceptors.add(QueuedInterceptorsWrapper(
      onRequest: (options, handler) async {
        final s = await _storage.read();
        if (s != null && options.extra['noAuth'] != true) {
          options.headers['Authorization'] = 'Bearer ${s.accessToken}';
        }
        handler.next(options);
      },
      onError: (e, handler) async {
        final req = e.requestOptions;
        if (e.response?.statusCode != 401 ||
            req.extra['noAuth'] == true ||
            req.extra['retried'] == true) {
          return handler.next(e);
        }
        final result = await _refresh();
        if (result != _RefreshResult.ok) {
          // Chỉ đăng xuất khi server từ chối refresh token; mất mạng thì giữ phiên.
          if (result == _RefreshResult.rejected) _onSessionExpired();
          return handler.next(e);
        }
        final s = await _storage.read();
        req.headers['Authorization'] = 'Bearer ${s!.accessToken}';
        req.extra['retried'] = true;
        try {
          handler.resolve(await _dio.fetch(req));
        } on DioException catch (err) {
          handler.next(err);
        }
      },
    ));
  }

  final Dio _dio;
  final TokenStorage _storage;
  final void Function() _onSessionExpired;
  final GuestHandler? _guest;

  /// Người dùng không đăng nhập thì không gọi server: trả số liệu tính trên máy, hoặc báo cần tài khoản.
  /// Trả về null khi đã đăng nhập (gọi server như bình thường).
  Future<Map<String, dynamic>?> _asGuest(String method, String path, {Map<String, dynamic>? query}) async {
    if (!((await _storage.read())?.isGuest ?? false)) return null;
    final res = await _guest?.call(method, path, query ?? const {});
    if (res == null) throw ApiException.accountRequired;
    return res;
  }

  Future<_RefreshResult> _refresh() async {
    final s = await _storage.read();
    if (s == null) return _RefreshResult.rejected;
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': s.refreshToken},
        options: Options(extra: {'noAuth': true}),
      );
      final d = res.data!;
      await _storage.write(s.copyWith(
        accessToken: d['access_token'] as String,
        refreshToken: d['refresh_token'] as String,
      ));
      return _RefreshResult.ok;
    } on DioException catch (e) {
      // Mất mạng: giữ phiên, người dùng vẫn nhập liệu offline (ADR-016).
      return e.response == null
          ? _RefreshResult.offline
          : _RefreshResult.rejected;
    }
  }

  Future<Map<String, dynamic>> get(String path,
          {Map<String, dynamic>? query}) async =>
      await _asGuest('GET', path, query: query) ??
      await _send(() => _dio.get(path, queryParameters: query));

  Future<Map<String, dynamic>> post(String path,
          {Object? body, bool auth = true, String? idempotencyKey}) async =>
      (auth ? await _asGuest('POST', path) : null) ??
      await _send(() => _dio.post(path,
          data: body,
          options: Options(extra: {'noAuth': !auth}, headers: {
            'Idempotency-Key': ?idempotencyKey,
          })));

  /// Tải file (PDF/Excel). Trả về nội dung và tên file server gợi ý.
  Future<({List<int> bytes, String? filename})> getBytes(String path, {Map<String, dynamic>? query}) async {
    await _asGuest('GET', path, query: query);
    try {
      final res = await _dio.get<List<int>>(path, queryParameters: query, options: Options(responseType: ResponseType.bytes));
      final cd = res.headers.value('content-disposition') ?? '';
      final m = RegExp(r'filename="?([^";]+)"?').firstMatch(cd);
      return (bytes: res.data ?? const <int>[], filename: m?.group(1));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, dynamic>> put(String path, {Object? body}) async =>
      await _asGuest('PUT', path) ??
      await _send(() => _dio.put(path, data: body));

  Future<Map<String, dynamic>> _send(
      Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      final data = res.data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

enum _RefreshResult { ok, offline, rejected }
