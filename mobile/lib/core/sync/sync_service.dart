import 'dart:convert';

import 'package:drift/drift.dart';

import '../../features/activity/data/activity_repository.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/crop_cycle/data/crop_cycle_repository.dart';
import '../../features/finance/data/finance_repository.dart';
import '../../features/orchard/data/orchard_repository.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import 'sync_state.dart';

/// Kết quả một lượt đồng bộ, dùng cho chỉ báo đồng bộ (WF-18).
class SyncRunResult {
  const SyncRunResult({required this.pushed, required this.offline});
  final int pushed;
  final bool offline;
}

/// Đẩy hàng đợi thao tác theo thứ tự rồi kéo dữ liệu mới (ADR-016).
///
/// Bản Phase 1a hiện dùng các endpoint REST của từng module; endpoint
/// /sync/push và /sync/pull theo con trỏ version sẽ thay thế ở PR đồng bộ.
class SyncService {
  SyncService(this._api, this._db, this._orchards, this._catalog, this._cycles, this._activities, this._finance);

  final ApiClient _api;
  final AppDatabase _db;
  final OrchardRepository _orchards;
  final CatalogRepository _catalog;
  final CropCycleRepository _cycles;
  final ActivityRepository _activities;
  final FinanceRepository _finance;
  bool _running = false;

  /// withMoney=false với vai trò không được xem số tiền: bỏ qua thu chi và phiếu bán.
  Future<SyncRunResult> run(String farmId, {bool withMoney = true}) async {
    if (_running) return const SyncRunResult(pushed: 0, offline: false);
    _running = true;
    try {
      final pushed = await _push(farmId);
      if (pushed < 0) return const SyncRunResult(pushed: 0, offline: true);
      await _orchards.pull(farmId);
      await _catalog.pull(farmId);
      final orchardIds =
          await (_db.selectOnly(_db.orchards)
                ..addColumns([_db.orchards.id])
                ..where(_db.orchards.farmId.equals(farmId)))
              .map((r) => r.read(_db.orchards.id)!)
              .get();
      await _cycles.pull(farmId, orchardIds);
      await _activities.pull(farmId);
      await _finance.pull(farmId, withMoney: withMoney);
      return SyncRunResult(pushed: pushed, offline: false);
    } on ApiException catch (e) {
      if (e.isNetwork) return const SyncRunResult(pushed: 0, offline: true);
      rethrow;
    } finally {
      _running = false;
    }
  }

  /// Trả về số thao tác đã đẩy, hoặc -1 nếu mất mạng giữa chừng.
  Future<int> _push(String farmId) async {
    final ops =
        await (_db.select(_db.syncOutbox)
              ..where((t) => t.farmId.equals(farmId) & t.state.equals('PENDING'))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    var pushed = 0;
    for (final op in ops) {
      final payload = jsonDecode(op.payload) as Map<String, dynamic>;
      try {
        final res = await _api.post(
          payload['path'] as String,
          body: payload['body'],
          idempotencyKey: op.idempotencyKey,
        );
        await _db.transaction(() async {
          await _setEntityState(op.entityType, op.entityId, SyncState.synced);
          await _applyServerRow(op.entityType, res);
          await (_db.update(
            _db.syncOutbox,
          )..where((t) => t.seq.equals(op.seq))).write(const SyncOutboxCompanion(state: Value('DONE')));
        });
        pushed++;
      } on ApiException catch (e) {
        if (e.isNetwork) return -1;
        // Xung đột hoặc dữ liệu bị từ chối: giữ lại để người dùng xử lý ở WF-18.
        final state = e.isConflict ? SyncState.conflict : SyncState.failed;
        await _db.transaction(() async {
          await _setEntityState(op.entityType, op.entityId, state);
          await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(op.seq))).write(
            SyncOutboxCompanion(
              state: Value(state.code),
              attempts: Value(op.attempts + 1),
              lastError: Value(e.message),
            ),
          );
        });
      }
    }
    return pushed;
  }

  Future<void> _setEntityState(String type, String id, SyncState s) async {
    final table = switch (type) {
      'orchard' => 'orchards',
      'orchard_block' => 'orchard_blocks',
      'product' => 'products',
      'crop_cycle' => 'crop_cycles',
      'activity' => 'activities',
      LedgerKind.harvest || LedgerKind.sale || LedgerKind.financeTxn => 'ledger_records',
      _ => null,
    };
    if (table == null) return;
    await _db.customUpdate(
      'UPDATE $table SET sync_state = ? WHERE id = ?',
      variables: [Variable.withString(s.code), Variable.withString(id)],
      updates: {_db.orchards, _db.orchardBlocks, _db.products, _db.cropCycles, _db.activities, _db.ledgerRecords},
    );
  }

  Future<void> _applyServerRow(String type, Map<String, dynamic> row) async {
    switch (type) {
      case 'orchard':
        await _orchards.saveServerOrchard(row);
      case 'orchard_block':
        await _orchards.saveServerBlock(row);
      case 'product':
        await _catalog.saveServerProduct(row);
      case 'crop_cycle':
        await _cycles.saveServerCycle(row);
      case 'activity':
        await _activities.saveServerActivity(row);
      case LedgerKind.harvest || LedgerKind.sale || LedgerKind.financeTxn || 'buyer':
        await _finance.saveServerRow(type, row);
    }
  }
}
