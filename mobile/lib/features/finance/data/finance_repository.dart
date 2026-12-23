import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../domain/finance.dart';

abstract final class LedgerKind {
  static const harvest = 'harvest';
  static const sale = 'sale';
  static const financeTxn = 'finance_txn';
}

/// Thu hoạch, phiếu bán và khoản thu/chi ghi tay, offline-first như hoạt động (ADR-016).
/// Số liệu tổng hợp (Tổng quan, Thu chi, báo cáo) do server tính và được lưu bản gần nhất trên máy.
class FinanceRepository {
  FinanceRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  // -------------------------------------------------------------------------
  // Đọc
  // -------------------------------------------------------------------------

  Stream<List<db.LedgerRecord>> watch(String farmId, String kind, {String? orchardId, bool includeCancelled = false, String? status, String? from, String? to, int limit = 200}) {
    final q = _db.select(_db.ledgerRecords)
      ..where((t) => t.farmId.equals(farmId) & t.kind.equals(kind))
      ..orderBy([(t) => OrderingTerm.desc(t.occurredOn), (t) => OrderingTerm.desc(t.localUpdatedAt)])
      ..limit(limit);
    if (status != null) q.where((t) => t.status.equals(status));
    if (from != null) q.where((t) => t.occurredOn.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.occurredOn.isSmallerOrEqualValue(to));
    if (!includeCancelled) q.where((t) => t.status.isNotValue('CANCELLED'));
    if (orchardId != null) q.where((t) => t.orchardId.equals(orchardId));
    return q.watch();
  }

  Stream<db.LedgerRecord?> watchOne(String id) =>
      (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// Đọc số liệu tổng hợp: lấy mới từ server, mất mạng thì dùng bản đã lưu (stale = true).
  Future<Cached<Map<String, dynamic>>?> cachedGet(String key, String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _api.get(path, query: query);
      final now = DateTime.now();
      await _db
          .into(_db.cachedResponses)
          .insertOnConflictUpdate(db.CachedResponsesCompanion.insert(key: key, body: jsonEncode(res), fetchedAt: now));
      return Cached(res, now);
    } on ApiException catch (e) {
      if (!e.useLocal) rethrow;
      final row = await (_db.select(_db.cachedResponses)..where((t) => t.key.equals(key))).getSingleOrNull();
      if (row == null) return null;
      return Cached(jsonDecode(row.body) as Map<String, dynamic>, row.fetchedAt, stale: true);
    }
  }

  Future<List<Map<String, dynamic>>> buyers(String farmId) => _parties(farmId, 'buyers', 'buyer');

  /// Nhà cung cấp vật tư (Phase 2): danh sách server + nhà cung cấp mới tạo trên máy chưa đẩy.
  Future<List<Map<String, dynamic>>> suppliers(String farmId) => _parties(farmId, 'suppliers', 'supplier');

  Future<List<Map<String, dynamic>>> _parties(String farmId, String list, String entity) async {
    final c = await cachedGet('$list:$farmId', '/farms/$farmId/$list');
    final local = await _pendingParties(farmId, entity);
    final server = (c?.value['items'] as List? ?? []).cast<Map<String, dynamic>>();
    return [...server, ...local.where((b) => server.every((s) => s['id'] != b['id']))];
  }

  Future<List<Map<String, dynamic>>> _pendingParties(String farmId, String entity) async {
    final ops =
        await (_db.select(_db.syncOutbox)
              ..where((t) => t.farmId.equals(farmId) & t.entityType.equals(entity) & t.state.isNotValue('DONE')))
            .get();
    return [for (final o in ops) ((jsonDecode(o.payload) as Map)['body'] as Map).cast<String, dynamic>()];
  }

  /// Sổ công nợ (Phase 2) cần mạng: số dư tính trên server từ chứng từ và các lần thanh toán.
  Future<Map<String, dynamic>> ledgerSummary(String farmId, String side) => _api.get('/farms/$farmId/ledgers/$side');

  Future<Map<String, dynamic>> ledgerDetail(String farmId, String side, String partyId) =>
      _api.get('/farms/$farmId/ledgers/$side/$partyId');

  /// Ghi một lần thu (phải thu) hoặc trả (phải trả) theo đối tác; server phân bổ vào chứng từ cũ nhất trước.
  Future<Map<String, dynamic>> recordLedgerPayment(
    String farmId,
    String side,
    String partyId, {
    required double amount,
    required String paidOn,
    String? method,
    String? notes,
  }) => _api.post(
    '/farms/$farmId/ledgers/$side/$partyId/payments',
    body: {
      'id': const Uuid().v4(),
      'paid_on': paidOn,
      'amount_vnd': amount.toStringAsFixed(0),
      'method': method,
      'notes': notes,
    },
  );

  // -------------------------------------------------------------------------
  // Ghi trên máy, đẩy lên sau
  // -------------------------------------------------------------------------

  /// Khoản thu/chi ghi tay (WF-19).
  Future<String> saveTransaction(
    String farmId, {
    required String kind,
    required String category,
    required double amount,
    required String occurredOn,
    String? paidOn,
    String? orchardId,
    String? orchardName,
    String? description,
    required bool confirm,
    String? editId,
  }) async {
    final id = editId ?? const Uuid().v4();
    final body = {
      'id': id,
      'kind': kind,
      'category': category,
      'orchard_id': orchardId,
      'occurred_on': occurredOn,
      'paid_on': paidOn,
      'amount_vnd': amount.toStringAsFixed(0),
      'description': description,
      'confirm': confirm,
    };
    await _db.transaction(() async {
      await _putLedger(
            editId,
            db.LedgerRecordsCompanion.insert(
              id: id,
              farmId: farmId,
              kind: LedgerKind.financeTxn,
              orchardId: Value(orchardId),
              occurredOn: occurredOn,
              status: confirm ? 'CONFIRMED' : 'DRAFT',
              title: description?.isNotEmpty == true ? description! : financeCategoryName(category),
              subtitle: Value(orchardName ?? 'Chung trang trại'),
              direction: Value(kind == 'REVENUE' ? 'IN' : 'OUT'),
              amount: Value(amount.toStringAsFixed(0)),
              data: Value(jsonEncode(body)),
              syncState: Value(SyncState.pending.code),
            ),
          );
      await _enqueueLedger(farmId, LedgerKind.financeTxn, id, 'finance/transactions', body, edit: editId != null);
    });
    return id;
  }

  /// Phiếu thu hoạch theo phân loại (WF-09). items: grade_id → kg.
  Future<String> saveHarvest(
    String farmId, {
    required String orchardId,
    required String orchardName,
    String? blockId,
    required String harvestedOn,
    required Map<String, double> items,
    String? notes,
    required bool confirm,
    String? editId,
  }) async {
    final id = editId ?? const Uuid().v4();
    final total = items.values.fold<double>(0, (s, v) => s + v);
    final body = {
      'id': id,
      'orchard_id': orchardId,
      'block_id': blockId,
      'harvested_on': harvestedOn,
      'items': [
        for (final e in items.entries) {'grade_id': e.key, 'weight_kg': decimalString(e.value)},
      ],
      'notes': notes,
      'confirm': confirm,
    };
    await _db.transaction(() async {
      await _putLedger(
            editId,
            db.LedgerRecordsCompanion.insert(
              id: id,
              farmId: farmId,
              kind: LedgerKind.harvest,
              orchardId: Value(orchardId),
              occurredOn: harvestedOn,
              status: confirm ? 'CONFIRMED' : 'DRAFT',
              title: 'Thu hoạch ${formatQty(total)} kg',
              subtitle: Value(orchardName),
              quantity: Value(decimalString(total)),
              data: Value(jsonEncode(body)),
              syncState: Value(SyncState.pending.code),
            ),
          );
      await _enqueueLedger(farmId, LedgerKind.harvest, id, 'harvests', body, edit: editId != null);
    });
    return id;
  }

  /// Ghi bản mới, hoặc ghi đè bản nháp đang sửa (giữ version server và phiếu bán đã gắn).
  Future<void> _putLedger(String? editId, db.LedgerRecordsCompanion c) async {
    if (editId == null) {
      await _db.into(_db.ledgerRecords).insert(c);
      return;
    }
    final row = await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(editId))).getSingle();
    await _db.into(_db.ledgerRecords).insertOnConflictUpdate(c.copyWith(
          serverVersion: Value(row.serverVersion),
          saleId: Value(row.saleId),
          localUpdatedAt: Value(DateTime.now()),
        ));
  }

  Future<void> _enqueueLedger(String farmId, String kind, String id, String list, Map<String, dynamic> body,
      {required bool edit}) async {
    if (!edit) {
      await _db.enqueue(
        farmId: farmId,
        entityType: kind,
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/$list',
        body: body,
      );
      return;
    }
    final row = await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(id))).getSingle();
    await _db.enqueueEdit(
      farmId: farmId,
      entityType: kind,
      entityId: id,
      path: '/farms/$farmId/$list/$id',
      body: body,
      baseVersion: row.serverVersion,
    );
  }

  /// Người mua mới (tạo trước phiếu bán trong cùng hàng đợi nên luôn được đẩy trước).
  Future<Map<String, dynamic>> createBuyer(String farmId, String name, {String? phone}) =>
      _createParty(farmId, 'buyer', 'buyers', name, phone: phone);

  /// Nhà cung cấp mới, tạo được khi mất mạng như người mua.
  Future<Map<String, dynamic>> createSupplier(String farmId, String name, {String? phone}) =>
      _createParty(farmId, 'supplier', 'suppliers', name, phone: phone);

  Future<Map<String, dynamic>> _createParty(String farmId, String entity, String list, String name, {String? phone}) async {
    final id = const Uuid().v4();
    final body = {'id': id, 'name': name.trim(), 'phone': phone};
    await _db.enqueue(
      farmId: farmId,
      entityType: entity,
      entityId: id,
      operation: OutboxOps.create,
      path: '/farms/$farmId/$list',
      body: body,
    );
    return body;
  }

  /// Phiếu bán (WF-23): theo kg từng loại hoặc bao vườn, kèm tiền cọc nếu có.
  Future<String> saveSale(
    String farmId, {
    String? buyerId,
    String? buyerName,
    String? orchardId,
    String? orchardName,
    required String soldOn,
    required bool lumpSum,
    List<SaleLineDraft> lines = const [],
    double? lumpSumTotal,
    List<String> harvestIds = const [],
    double? deposit,
    String? depositOn,
    String? notes,
    required bool confirm,
    String? editId,
  }) async {
    final id = editId ?? const Uuid().v4();
    final total = lumpSum ? (lumpSumTotal ?? 0) : saleTotal(lines);
    final body = {
      'id': id,
      'buyer_id': buyerId,
      'orchard_id': orchardId,
      'sold_on': soldOn,
      'sale_type': lumpSum ? 'LUMP_SUM' : 'BY_WEIGHT',
      'items': lumpSum ? <Object>[] : [for (final l in lines) l.toJson()],
      'total_vnd': lumpSum && lumpSumTotal != null ? lumpSumTotal.toStringAsFixed(0) : null,
      'harvest_ids': harvestIds,
      'notes': notes,
      'confirm': confirm,
    };
    final payments = [
      if (deposit != null && deposit > 0)
        {
          'id': const Uuid().v4(),
          'paid_on': depositOn ?? soldOn,
          'amount_vnd': deposit.toStringAsFixed(0),
          'is_deposit': true,
        },
    ];
    final kg = lines.fold<double>(0, (s, l) => s + l.weightKg);
    await _db.transaction(() async {
      // Sửa nháp: tiền đã nhận ghi ở màn chi tiết phiếu, giữ nguyên.
      final old = editId == null
          ? const <String, dynamic>{}
          : jsonDecode((await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(id))).getSingle()).data)
                as Map<String, dynamic>;
      await _putLedger(
            editId,
            db.LedgerRecordsCompanion.insert(
              id: id,
              farmId: farmId,
              kind: LedgerKind.sale,
              orchardId: Value(orchardId),
              occurredOn: soldOn,
              status: confirm ? 'CONFIRMED' : 'DRAFT',
              title: _saleTitle(buyerName, lumpSum),
              subtitle: Value(orchardName ?? ''),
              direction: const Value('IN'),
              amount: Value(total.toStringAsFixed(0)),
              quantity: Value(kg > 0 ? decimalString(kg) : null),
              data: Value(jsonEncode({
                ...body,
                'buyer_name': buyerName,
                'paid_vnd': editId == null ? deposit ?? 0 : old['paid_vnd'] ?? 0,
                'payments': editId == null ? payments : old['payments'] ?? const [],
              })),
              syncState: Value(SyncState.pending.code),
            ),
          );
      if (editId != null) {
        await (_db.update(_db.ledgerRecords)..where((t) => t.saleId.equals(id)))
            .write(const db.LedgerRecordsCompanion(saleId: Value(null)));
      }
      for (final h in harvestIds) {
        await (_db.update(
          _db.ledgerRecords,
        )..where((t) => t.id.equals(h))).write(db.LedgerRecordsCompanion(saleId: Value(id)));
      }
      // Không gửi 'payments' khi sửa: phiếu chưa lên máy chủ thì tiền cọc trong thao tác tạo đang chờ được giữ lại.
      await _enqueueLedger(farmId, LedgerKind.sale, id, 'sales', editId == null ? {...body, 'payments': payments} : body,
          edit: editId != null);
    });
    return id;
  }

  /// Ghi tiền cọc hoặc thanh toán cho phiếu bán.
  Future<void> addPayment(String farmId, String saleId, {required double amount, required String paidOn, bool deposit = false}) {
    final body = {
      'id': const Uuid().v4(),
      'paid_on': paidOn,
      'amount_vnd': amount.toStringAsFixed(0),
      'is_deposit': deposit,
    };
    return _db.transaction(() async {
      final row = await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(saleId))).getSingleOrNull();
      if (row != null) {
        final data = jsonDecode(row.data) as Map<String, dynamic>;
        data['paid_vnd'] = money(data['paid_vnd']) + amount;
        final payments = [...(data['payments'] as List? ?? const []), body];
        data['payments'] = payments;
        await (_db.update(_db.ledgerRecords)..where((t) => t.id.equals(saleId))).write(
          db.LedgerRecordsCompanion(data: Value(jsonEncode(data)), syncState: Value(SyncState.pending.code)),
        );
      }
      await _db.enqueue(
        farmId: farmId,
        entityType: LedgerKind.sale,
        entityId: saleId,
        operation: OutboxOps.create,
        path: '/farms/$farmId/sales/$saleId/payments',
        body: body,
      );
    });
  }

  /// Xác nhận phiếu bán nháp (cần mạng để server ghi doanh thu; trên máy cập nhật trạng thái ngay).
  Future<void> confirmSale(String farmId, String saleId) => _db.transaction(() async {
    await (_db.update(_db.ledgerRecords)..where((t) => t.id.equals(saleId))).write(
      db.LedgerRecordsCompanion(status: const Value('CONFIRMED'), syncState: Value(SyncState.pending.code)),
    );
    await _db.enqueue(
      farmId: farmId,
      entityType: LedgerKind.sale,
      entityId: saleId,
      operation: OutboxOps.create,
      path: '/farms/$farmId/sales/$saleId/confirm',
      body: const {},
    );
  });

  /// Xác nhận bản nháp thu hoạch hoặc khoản thu/chi (quản lý/chủ); server tính vào tổng khi đồng bộ.
  Future<void> confirmRecord(String farmId, String kind, String id) =>
      _recordAction(farmId, kind, id, 'confirm', 'CONFIRMED', const {});

  /// Hủy thu hoạch hoặc khoản thu/chi ghi sai. Bản đã xác nhận cần lý do.
  Future<void> cancelRecord(String farmId, String kind, String id, {String? reason}) =>
      _recordAction(farmId, kind, id, 'cancel', 'CANCELLED', {if (reason != null && reason.isNotEmpty) 'reason': reason});

  Future<void> _recordAction(
    String farmId,
    String kind,
    String id,
    String action,
    String status,
    Map<String, dynamic> body,
  ) {
    final base = switch (kind) {
      LedgerKind.harvest => 'harvests',
      LedgerKind.financeTxn => 'finance/transactions',
      LedgerKind.sale => 'sales',
      _ => throw ArgumentError('Không hỗ trợ $kind'),
    };
    return _db.transaction(() async {
      await (_db.update(_db.ledgerRecords)..where((t) => t.id.equals(id))).write(
        db.LedgerRecordsCompanion(
          status: Value(status),
          syncState: Value(SyncState.pending.code),
          localUpdatedAt: Value(DateTime.now()),
        ),
      );
      await _db.enqueue(
        farmId: farmId,
        entityType: kind,
        entityId: id,
        operation: 'ACTION',
        path: '/farms/$farmId/$base/$id/$action',
        body: body,
      );
    });
  }

  /// Hủy phiếu bán ghi sai (server chỉ cho hủy khi không còn lần thanh toán nào).
  /// Các lần thu hoạch của phiếu trở về "chưa bán" ngay trên máy.
  Future<void> cancelSale(String farmId, String saleId, {String? reason}) async {
    await _recordAction(farmId, LedgerKind.sale, saleId, 'cancel', 'CANCELLED', {
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    await (_db.update(_db.ledgerRecords)..where((t) => t.saleId.equals(saleId)))
        .write(const db.LedgerRecordsCompanion(saleId: Value(null)));
  }

  /// Xóa một lần thanh toán ghi nhầm của phiếu bán.
  Future<void> deleteSalePayment(String farmId, String saleId, String paymentId) => _db.transaction(() async {
    final row = await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(saleId))).getSingleOrNull();
    if (row != null) {
      final data = jsonDecode(row.data) as Map<String, dynamic>;
      final payments = [...(data['payments'] as List? ?? const [])];
      final removed = payments.where((p) => (p as Map)['id'] == paymentId).toList();
      payments.removeWhere((p) => (p as Map)['id'] == paymentId);
      data['payments'] = payments;
      for (final p in removed) {
        data['paid_vnd'] = money(data['paid_vnd']) - money((p as Map)['amount_vnd']);
      }
      await (_db.update(_db.ledgerRecords)..where((t) => t.id.equals(saleId))).write(
        db.LedgerRecordsCompanion(data: Value(jsonEncode(data)), syncState: Value(SyncState.pending.code)),
      );
    }
    await _db.enqueue(
      farmId: farmId,
      entityType: LedgerKind.sale,
      entityId: saleId,
      operation: 'ACTION',
      path: '/farms/$farmId/sales/$saleId/payments/$paymentId/delete',
      body: const {},
    );
  });

  // -------------------------------------------------------------------------
  // Dữ liệu từ server
  // -------------------------------------------------------------------------

  /// Kéo 100 chứng từ gần nhất mỗi loại; giao thức /sync theo con trỏ thay thế ở PR đồng bộ.
  Future<void> pull(String farmId, {required bool withMoney}) async {
    final harvests = await _api.get('/farms/$farmId/harvests', query: {'limit': '100'});
    final batches = <String, List<Map<String, dynamic>>>{
      LedgerKind.harvest: (harvests['items'] as List? ?? []).cast<Map<String, dynamic>>(),
    };
    if (withMoney) {
      final txns = await _api.get('/farms/$farmId/finance/transactions', query: {'limit': '100'});
      final sales = await _api.get('/farms/$farmId/sales', query: {'limit': '100'});
      batches[LedgerKind.financeTxn] = (txns['items'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .where((t) => t['source_type'] == 'manual')
          .toList();
      batches[LedgerKind.sale] = (sales['items'] as List? ?? []).cast<Map<String, dynamic>>();
      await cachedGet('buyers:$farmId', '/farms/$farmId/buyers');
    }
    await cachedGet('suppliers:$farmId', '/farms/$farmId/suppliers');
    await cachedGet('warehouses:$farmId', '/farms/$farmId/warehouses');
    await _db.transaction(() async {
      for (final e in batches.entries) {
        for (final row in e.value) {
          await saveServerRow(e.key, row);
        }
      }
    });
  }

  Future<void> saveServerRow(String kind, Map<String, dynamic> r) async {
    // Người mua không lưu bảng riêng: danh sách đọc lại từ server mỗi lần mở form.
    if (kind == 'buyer') return;
    final id = r['id'] as String;
    final local = await (_db.select(_db.ledgerRecords)..where((t) => t.id.equals(id))).getSingleOrNull();
    // Bản trên máy còn thay đổi chưa đẩy: giữ lại.
    if (local != null && local.syncState != SyncState.synced.code) return;
    final companion = switch (kind) {
      LedgerKind.harvest => db.LedgerRecordsCompanion.insert(
        id: id,
        farmId: r['farm_id'] as String,
        kind: kind,
        orchardId: Value(r['orchard_id'] as String?),
        occurredOn: r['harvested_on'] as String,
        status: r['status'] as String,
        title: 'Thu hoạch ${formatQty(money(r['total_kg']))} kg',
        subtitle: Value([r['orchard_name'], r['block_name']].whereType<String>().join(' · ')),
        quantity: Value('${r['total_kg']}'),
        saleId: Value(r['sale_id'] as String?),
        data: Value(jsonEncode(r)),
        serverVersion: Value((r['version'] as num?)?.toInt()),
        syncState: Value(SyncState.synced.code),
      ),
      LedgerKind.sale => db.LedgerRecordsCompanion.insert(
        id: id,
        farmId: r['farm_id'] as String,
        kind: kind,
        orchardId: Value(r['orchard_id'] as String?),
        occurredOn: r['sold_on'] as String,
        status: r['status'] as String,
        title: _saleTitle(r['buyer_name'] as String?, r['sale_type'] == 'LUMP_SUM'),
        subtitle: Value(r['orchard_name'] as String? ?? ''),
        direction: const Value('IN'),
        amount: Value('${r['total_vnd']}'),
        quantity: Value(money(r['total_kg']) > 0 ? '${r['total_kg']}' : null),
        data: Value(jsonEncode(r)),
        serverVersion: Value((r['version'] as num?)?.toInt()),
        syncState: Value(SyncState.synced.code),
      ),
      _ => db.LedgerRecordsCompanion.insert(
        id: id,
        farmId: r['farm_id'] as String,
        kind: LedgerKind.financeTxn,
        orchardId: Value(r['orchard_id'] as String?),
        occurredOn: r['occurred_on'] as String,
        status: r['status'] as String,
        title: (r['description'] as String?)?.isNotEmpty == true
            ? r['description'] as String
            : r['category_name'] as String? ?? financeCategoryName(r['category'] as String),
        subtitle: Value(r['orchard_name'] as String? ?? 'Chung trang trại'),
        direction: Value(r['kind'] == 'REVENUE' ? 'IN' : 'OUT'),
        amount: Value('${r['amount_vnd']}'),
        data: Value(jsonEncode(r)),
        serverVersion: Value((r['version'] as num?)?.toInt()),
        syncState: Value(SyncState.synced.code),
      ),
    };
    await _db.into(_db.ledgerRecords).insertOnConflictUpdate(companion);
    if (kind == LedgerKind.sale) {
      final harvests = (r['harvests'] as List? ?? []).cast<Map<String, dynamic>>();
      for (final h in harvests) {
        await (_db.update(
          _db.ledgerRecords,
        )..where((t) => t.id.equals(h['id'] as String))).write(db.LedgerRecordsCompanion(saleId: Value(id)));
      }
    }
  }

  static String _saleTitle(String? buyer, bool lumpSum) =>
      ['Bán sầu riêng${lumpSum ? ' (bao vườn)' : ''}', ?buyer].join(' · ');
}
