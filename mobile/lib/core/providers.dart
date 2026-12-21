import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database/app_database.dart';
import 'network/api_client.dart';
import 'storage/token_storage.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/guest/data/guest_api.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

/// Số liệu tính trên máy cho người dùng không đăng nhập.
final guestApiProvider = Provider<GuestApi>((ref) => GuestApi(ref.watch(databaseProvider)));

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    storage: ref.watch(tokenStorageProvider),
    onSessionExpired: () =>
        ref.read(authControllerProvider.notifier).onSessionExpired(),
    guest: (method, path, query) => ref.read(guestApiProvider).handle(method, path, query),
  );
});
