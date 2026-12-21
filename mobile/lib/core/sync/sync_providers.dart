import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/orchard/presentation/orchard_providers.dart';
import '../../features/shared_providers.dart';
import '../providers.dart';
import 'outbox.dart';
import 'sync_service.dart';
import 'sync_state.dart';

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    ref.watch(apiClientProvider),
    ref.watch(databaseProvider),
    ref.watch(orchardRepositoryProvider),
    ref.watch(catalogRepositoryProvider),
    ref.watch(cropCycleRepositoryProvider),
    ref.watch(activityRepositoryProvider),
    ref.watch(financeRepositoryProvider),
  ),
);

/// Tóm tắt hàng đợi cho chỉ báo đồng bộ trên thanh trên cùng.
class SyncSummary {
  const SyncSummary({this.pending = 0, this.failed = 0, this.conflicts = 0});
  final int pending;
  final int failed;
  final int conflicts;
}

final syncSummaryProvider = StreamProvider<SyncSummary>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchOpenOutbox().map(
    (ops) => SyncSummary(
      pending: ops.where((o) => o.state == SyncState.pending.code).length,
      failed: ops.where((o) => o.state == SyncState.failed.code).length,
      conflicts: ops.where((o) => o.state == SyncState.conflict.code).length,
    ),
  );
});

/// true khi lần đồng bộ gần nhất không tới được server.
final offlineProvider = NotifierProvider<OfflineNotifier, bool>(OfflineNotifier.new);

class OfflineNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool v) => state = v;
}

/// true khi máy đã tải xong dữ liệu trang trại ít nhất một lần (đã có con trỏ đồng bộ).
/// Trước đó Tổng quan chưa có vườn, việc, ... vì chưa tải về, không phải vì trang trại trống.
final initialSyncDoneProvider = StreamProvider<bool>((ref) {
  final s = ref.watch(authControllerProvider).value;
  if (s is! SignedIn || s.farm == null || s.isGuest) return Stream.value(true);
  final db = ref.watch(databaseProvider);
  return (db.select(db.cachedResponses)..where((t) => t.key.equals(SyncService.cursorKey(s.farm!.id))))
      .watchSingleOrNull()
      .map((row) => row != null);
});

/// Tăng mỗi khi một lượt đồng bộ gửi hoặc nhận được thay đổi. Các số liệu do máy chủ tính
/// (Tổng quan, Thu chi, báo cáo) theo dõi giá trị này để tải lại: trước đây Tổng quan giữ
/// số cũ (ví dụ "Năm 2026") trong khi tab Thu chi đã thấy mùa vụ vừa đồng bộ ("Vụ 2026-2027").
final syncGenerationProvider = NotifierProvider<SyncGeneration, int>(SyncGeneration.new);

class SyncGeneration extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;

  void bumpIfChanged(SyncRunResult r) {
    if (r.pushed > 0 || r.pulled > 0) state++;
  }
}
