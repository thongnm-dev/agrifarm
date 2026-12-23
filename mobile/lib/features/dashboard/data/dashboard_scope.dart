import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' show AppDatabase, CachedResponsesCompanion;
import '../../../core/providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';

/// Phạm vi đang xem trên Tổng quan: null = Tất cả vườn. Nhớ trên máy theo từng trang trại,
/// mở lại app vẫn ở vườn đã chọn.
final dashboardScopeProvider = NotifierProvider<DashboardScope, String?>(DashboardScope.new);

String dashboardScopeKey(String farmId) => 'ui:dashboard_scope:$farmId';

class DashboardScope extends Notifier<String?> {
  @override
  String? build() {
    final farmId = ref.watch(authControllerProvider.select((s) => switch (s.value) {
      SignedIn(:final farm) => farm?.id,
      _ => null,
    }));
    _touched = false;
    if (farmId != null) _restore(ref.watch(databaseProvider), farmId);
    return null;
  }

  Future<void> _restore(AppDatabase db, String farmId) async {
    // Người dùng có thể chọn vườn, đổi trang trại hoặc đóng app trong lúc đọc.
    var active = true;
    ref.onDispose(() => active = false);
    final saved = await (db.select(db.cachedResponses)..where((t) => t.key.equals(dashboardScopeKey(farmId)))).getSingleOrNull();
    if (saved == null || saved.body.isEmpty) return;
    // Vườn đã bị xóa hoặc không còn trên máy: về "Tất cả vườn".
    final orchard = await (db.select(db.orchards)..where((t) => t.id.equals(saved.body) & t.farmId.equals(farmId))).getSingleOrNull();
    if (active && orchard != null && !_touched) state = saved.body;
  }

  bool _touched = false;

  void set(String? orchardId) {
    _touched = true;
    state = orchardId;
    final auth = ref.read(authControllerProvider).value;
    final farmId = auth is SignedIn ? auth.farm?.id : null;
    if (farmId == null) return;
    final db = ref.read(databaseProvider);
    db.into(db.cachedResponses).insertOnConflictUpdate(CachedResponsesCompanion.insert(
      key: dashboardScopeKey(farmId),
      body: orchardId ?? '',
      fetchedAt: DateTime.now(),
    ));
  }
}
