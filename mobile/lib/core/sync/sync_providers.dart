import 'package:flutter_riverpod/flutter_riverpod.dart';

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
