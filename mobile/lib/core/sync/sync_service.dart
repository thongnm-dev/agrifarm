import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../features/activity/data/activity_repository.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/crop_cycle/data/crop_cycle_repository.dart';
import '../../features/finance/data/finance_repository.dart';
import '../../features/guest/data/local_farm.dart';
import '../../features/orchard/data/orchard_repository.dart';
import '../../features/task/data/task_repository.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import 'sync_state.dart';

/// Kết quả một lượt đồng bộ, dùng cho chỉ báo đồng bộ (WF-18).
class SyncRunResult {
  const SyncRunResult({required this.pushed, required this.offline, this.pulled = 0});
  final int pushed;
  final int pulled;
  final bool offline;
}

/// Đồng bộ theo ADR-016: đẩy hàng đợi thao tác qua /sync/push (op_id = idempotency key,
/// base_version khi sửa), rồi kéo thay đổi qua /sync/pull theo con trỏ version.
class SyncService {
  SyncService(this._api, this._db, this._orchards, this._catalog, this._cycles, this._activities, this._finance);

  final ApiClient _api;
  final AppDatabase _db;
  final OrchardRepository _orchards;
  final CatalogRepository _catalog;
  final CropCycleRepository _cycles;
  final ActivityRepository _activities;
  final FinanceRepository _finance;
  late final TaskRepository _tasks = TaskRepository(_db);
  late final LocalFarmStore _localFarms = LocalFarmStore(_api, _db, _catalog);
  bool _running = false;

  static const _pushBatch = 100;
  static const _pullLimit = 200;

  static String cursorKey(String farmId) => 'sync_cursor:$farmId';

  /// withMoney giữ cho tương thích; server tự lọc dữ liệu tiền theo vai trò.
  Future<SyncRunResult> run(String farmId, {bool withMoney = true}) async {
    if (_running) return const SyncRunResult(pushed: 0, offline: false);
    _running = true;
    try {
      // Trang trại tạo lúc chưa đăng nhập: đưa lên tài khoản trước, rồi mới đẩy dữ liệu của nó.
      await _localFarms.ensureUploaded(farmId);
      final pushed = await _push(farmId);
      if (pushed < 0) return const SyncRunResult(pushed: 0, offline: true);
      final pulled = await _pull(farmId);
      return SyncRunResult(pushed: pushed, pulled: pulled, offline: false);
    } on ApiException catch (e) {
      if (e.isNetwork) return const SyncRunResult(pushed: 0, offline: true);
      rethrow;
    } finally {
      _running = false;
    }
  }

  // -------------------------------------------------------------------------
  // Push
  // -------------------------------------------------------------------------

  /// Trả về số thao tác đã ghi lên server, hoặc -1 nếu mất mạng.
  Future<int> _push(String farmId) async {
    var pushed = 0;
    while (true) {
      final ops =
          await (_db.select(_db.syncOutbox)
                ..where((t) => t.farmId.equals(farmId) & t.state.equals(SyncState.pending.code))
                ..orderBy([(t) => OrderingTerm.asc(t.seq)])
                ..limit(_pushBatch))
              .get();
      if (ops.isEmpty) return pushed;
      final prefix = '/farms/$farmId';
      final payloads = {for (final o in ops) o.seq: jsonDecode(o.payload) as Map<String, dynamic>};
      final Map<String, dynamic> res;
      try {
        res = await _api.post(
          '$prefix/sync/push',
          body: {
            'schema_version': _db.schemaVersion,
            'ops': [
              for (final o in ops)
                {
                  'op_id': o.idempotencyKey,
                  'method': payloads[o.seq]!['method'] ?? 'POST',
                  'path': (payloads[o.seq]!['path'] as String).replaceFirst(prefix, ''),
                  'body': payloads[o.seq]!['body'],
                  'base_version': ?payloads[o.seq]!['base_version'],
                },
            ],
          },
        );
      } on ApiException catch (e) {
        if (e.isNetwork) return -1;
        rethrow;
      }
      final byOp = {for (final o in ops) o.idempotencyKey: o};
      var progressed = false;
      for (final r in (res['results'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final op = byOp[r['op_id']];
        if (op == null) continue;
        switch (r['status']) {
          case 'applied':
            await _db.transaction(() async {
              await _setEntityState(op.entityType, op.entityId, SyncState.synced);
              if (r['row'] is Map<String, dynamic>) await applyRow(op.entityType, r['row'] as Map<String, dynamic>);
              await _markOp(op, 'DONE');
            });
            pushed++;
            progressed = true;
          case 'conflict' || 'rejected':
            final state = r['status'] == 'conflict' ? SyncState.conflict : SyncState.failed;
            final p = payloads[op.seq]!;
            if (r['row'] != null) p['server_row'] = r['row'];
            p['error_code'] = errorCode(r['error']);
            await _db.transaction(() async {
              await _setEntityState(op.entityType, op.entityId, state);
              await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(op.seq))).write(
                SyncOutboxCompanion(
                  state: Value(state.code),
                  attempts: Value(op.attempts + 1),
                  lastError: Value(errorMessage(r['error'])),
                  payload: Value(jsonEncode(p)),
                ),
              );
            });
            progressed = true;
          default:
            // retry: lỗi tạm thời ở server, giữ nguyên để lần sau đẩy lại.
            return pushed;
        }
      }
      if (!progressed || ops.length < _pushBatch) return pushed;
    }
  }

  /// Thông báo lỗi tiếng Việt từ phần error của kết quả thao tác.
  static String errorMessage(Object? error) {
    if (error is Map) {
      final e = error['error'] is Map ? error['error'] as Map : error;
      final msg = e['message'];
      if (msg is String && msg.isNotEmpty) return msg;
    }
    return 'Máy chủ từ chối thao tác';
  }

  static String? errorCode(Object? error) {
    if (error is! Map) return null;
    final e = error['error'] is Map ? error['error'] as Map : error;
    return e['code'] as String?;
  }

  Future<void> _markOp(SyncOutboxData op, String state) => (_db.update(
    _db.syncOutbox,
  )..where((t) => t.seq.equals(op.seq))).write(SyncOutboxCompanion(state: Value(state), lastError: const Value(null)));

  /// Thử lại thao tác bị lỗi hoặc xung đột (sau khi người dùng xem ở WF-18). Phải đổi op_id: máy chủ nhớ
  /// kết quả theo op_id nên gửi lại mã cũ luôn nhận lại đúng lỗi cũ. Thao tác chưa được ghi nên không bị trùng.
  Future<void> retry(int seq) => _requeue(seq);

  /// Giữ bản trên máy: gửi lại với version hiện tại của máy chủ, ghi đè bản kia.
  Future<void> keepMine(int seq) => _requeue(seq, overwrite: true);

  Future<void> _requeue(int seq, {bool overwrite = false}) => _db.transaction(() async {
    final op = await (_db.select(_db.syncOutbox)..where((t) => t.seq.equals(seq))).getSingleOrNull();
    if (op == null) return;
    final p = jsonDecode(op.payload) as Map<String, dynamic>;
    final version = ((p['server_row'] as Map?)?['version'] as num?)?.toInt();
    if (overwrite && version != null) p['base_version'] = version;
    p
      ..remove('server_row')
      ..remove('error_code');
    await _setEntityState(op.entityType, op.entityId, SyncState.pending);
    await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(seq))).write(
      SyncOutboxCompanion(
        state: Value(SyncState.pending.code),
        lastError: const Value(null),
        idempotencyKey: Value(const Uuid().v4()),
        payload: Value(jsonEncode(p)),
      ),
    );
  });

  /// Tải lại bản hiện tại trên máy chủ trước khi so sánh: từ lúc xung đột, máy khác có thể đã sửa tiếp,
  /// mà lượt kéo về bỏ qua bản ghi đang xung đột. Mất mạng thì dùng bản đã nhận lúc xung đột.
  Future<void> refreshConflict(int seq) async {
    final op = await (_db.select(_db.syncOutbox)..where((t) => t.seq.equals(seq))).getSingleOrNull();
    if (op == null || op.state != SyncState.conflict.code) return;
    final p = jsonDecode(op.payload) as Map<String, dynamic>;
    if (p['server_row'] == null) return;
    final Map<String, dynamic> row;
    try {
      row = await _api.get(p['path'] as String);
    } on ApiException {
      return;
    }
    if (row['id'] != op.entityId) return;
    p['server_row'] = row;
    await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(seq) & t.state.equals(SyncState.conflict.code)))
        .write(SyncOutboxCompanion(payload: Value(jsonEncode(p))));
  }

  /// Bỏ thay đổi trên máy, giữ bản trên server (giải quyết xung đột ở WF-18).
  Future<void> discard(int seq) => _db.transaction(() async {
    final op = await (_db.select(_db.syncOutbox)..where((t) => t.seq.equals(seq))).getSingleOrNull();
    if (op == null) return;
    final p = jsonDecode(op.payload) as Map<String, dynamic>;
    final row = p['server_row'];
    await _setEntityState(op.entityType, op.entityId, SyncState.synced);
    if (row is Map<String, dynamic>) {
      await applyRow(op.entityType, row);
    } else if (op.operation == 'CREATE' && !_isChildOp(p['path'] as String? ?? '')) {
      // Bản tạo mới bị từ chối và không có trên server: xóa khỏi máy.
      await _deleteLocal(op.entityType, op.entityId);
    } else {
      // Không có bản của server để trả lại (vd. chốt mùa vụ bị từ chối): lần đồng bộ sau kéo lại từ đầu,
      // nếu không bản trên máy giữ mãi thay đổi mà server đã từ chối.
      await _resetCursor(op.farmId);
    }
    if (op.entityType == 'stock_count') await _resetCursor(op.farmId);
    await _markOp(op, 'DONE');
  });

  /// Thao tác con (thanh toán, xác nhận, chuyển giai đoạn) không tạo bản ghi riêng trên máy.
  static bool _isChildOp(String path) =>
      path.endsWith('/payments') || path.endsWith('/confirm') || path.endsWith('/stages') || path.endsWith('/tree-counts');

  // -------------------------------------------------------------------------
  // Pull
  // -------------------------------------------------------------------------

  Future<int> readCursor(String farmId) async {
    final row = await (_db.select(_db.cachedResponses)..where((t) => t.key.equals(cursorKey(farmId)))).getSingleOrNull();
    return int.tryParse(row?.body ?? '') ?? 0;
  }

  Future<void> _resetCursor(String farmId) =>
      (_db.delete(_db.cachedResponses)..where((t) => t.key.equals(cursorKey(farmId)))).go();

  Future<int> _pull(String farmId) async {
    var cursor = await readCursor(farmId);
    var applied = 0;
    for (var page = 0; page < 1000; page++) {
      final res = await _api.get(
        '/farms/$farmId/sync/pull',
        query: {'cursor': '$cursor', 'limit': '$_pullLimit', 'schema_version': '${_db.schemaVersion}'},
      );
      final changes = (res['changes'] as List? ?? const []).cast<Map<String, dynamic>>();
      final next = (res['next_cursor'] as num?)?.toInt() ?? cursor;
      await _db.transaction(() async {
        for (final ch in changes) {
          await applyChange(farmId, ch);
        }
        await _db
            .into(_db.cachedResponses)
            .insertOnConflictUpdate(
              CachedResponsesCompanion.insert(key: cursorKey(farmId), body: '$next', fetchedAt: DateTime.now()),
            );
      });
      applied += changes.length;
      if (res['has_more'] != true || next <= cursor) break;
      cursor = next;
    }
    return applied;
  }

  /// Áp dụng một thay đổi kéo về. Bản trên máy còn thay đổi chưa đẩy được giữ nguyên (các hàm saveServer*).
  Future<void> applyChange(String farmId, Map<String, dynamic> ch) async {
    final type = ch['type'] as String;
    final id = ch['id'] as String;
    if (ch['deleted'] == true) {
      await _deleteLocal(type, id);
      return;
    }
    final data = ch['data'];
    if (data is! Map<String, dynamic>) return;
    switch (type) {
      case 'catalog':
        await _catalog.applyCatalog(farmId, data);
      case 'buyers' || 'suppliers' || 'warehouses':
        await _db
            .into(_db.cachedResponses)
            .insertOnConflictUpdate(
              CachedResponsesCompanion.insert(key: '$type:$farmId', body: jsonEncode(data), fetchedAt: DateTime.now()),
            );
      default:
        await applyRow(type, data);
    }
  }

  Future<void> applyRow(String type, Map<String, dynamic> row) async {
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
      case 'task':
        await _tasks.saveServerTask(row);
      case LedgerKind.harvest || LedgerKind.sale || LedgerKind.financeTxn || 'buyer':
        await _finance.saveServerRow(type, row);
    }
  }

  static String? _table(String type) => switch (type) {
    'orchard' => 'orchards',
    'orchard_block' => 'orchard_blocks',
    'product' => 'products',
    'crop_cycle' => 'crop_cycles',
    'activity' => 'activities',
    'task' => 'tasks',
    LedgerKind.harvest || LedgerKind.sale || LedgerKind.financeTxn => 'ledger_records',
    _ => null,
  };

  Set<TableInfo> get _syncedTables => {
    _db.orchards,
    _db.orchardBlocks,
    _db.products,
    _db.cropCycles,
    _db.activities,
    _db.ledgerRecords,
    _db.tasks,
  };

  Future<void> _deleteLocal(String type, String id) async {
    final table = _table(type);
    if (table == null) return;
    await _db.customUpdate(
      'DELETE FROM $table WHERE id = ? AND sync_state = ?',
      variables: [Variable.withString(id), Variable.withString(SyncState.synced.code)],
      updates: _syncedTables,
      updateKind: UpdateKind.delete,
    );
  }

  Future<void> _setEntityState(String type, String id, SyncState s) async {
    final table = _table(type);
    if (table == null) return;
    await _db.customUpdate(
      'UPDATE $table SET sync_state = ? WHERE id = ?',
      variables: [Variable.withString(s.code), Variable.withString(id)],
      updates: _syncedTables,
    );
  }
}
