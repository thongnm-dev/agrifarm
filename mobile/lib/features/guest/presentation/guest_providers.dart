import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../data/local_farm.dart';

/// Đang dùng app không đăng nhập.
final isGuestProvider = Provider<bool>((ref) {
  final s = ref.watch(authControllerProvider).value;
  return s is SignedIn && s.isGuest;
});

final localFarmStoreProvider = Provider<LocalFarmStore>((ref) => LocalFarmStore(
      ref.watch(apiClientProvider),
      ref.watch(databaseProvider),
      ref.watch(catalogRepositoryProvider),
    ));

/// Khi không đăng nhập: mỗi lần ghi (mọi thao tác đều qua hàng đợi) thì tính lại tồn kho trên máy
/// và báo các màn hình tải lại tổng thu chi. App giữ provider này sống suốt phiên.
final guestUpkeepProvider = Provider<void>((ref) {
  final s = ref.watch(authControllerProvider).value;
  if (s is! SignedIn || !s.isGuest || s.farm == null) return;
  final farmId = s.farm!.id;
  final db = ref.watch(databaseProvider);
  final api = ref.watch(guestApiProvider);

  Future<void> refresh() async {
    await api.refreshStock(farmId);
    if (ref.mounted) ref.read(syncGenerationProvider.notifier).bump();
  }

  final sub = db.tableUpdates(TableUpdateQuery.onTable(db.syncOutbox)).listen((_) => refresh());
  ref.onDispose(sub.cancel);
  unawaited(refresh());
});
