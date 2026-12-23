import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../catalog/data/catalog_repository.dart';
import 'default_catalog.dart';

/// Trang trại tạo trên máy khi dùng app không đăng nhập, và việc chuyển nó lên tài khoản sau này.
/// Trang trại chưa có trên server là trang trại chưa có `serverVersion`.
class LocalFarmStore {
  LocalFarmStore(this._api, this._db, this._catalog);

  final ApiClient _api;
  final db.AppDatabase _db;
  final CatalogRepository _catalog;

  /// Tạo trang trại kèm danh mục mặc định, không cần mạng.
  Future<String> create(String name) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await _db.into(_db.farms).insert(db.FarmsCompanion.insert(id: id, name: name.trim(), role: 'OWNER'));
      await _catalog.applyCatalog(id, defaultCatalogJson(const Uuid().v4));
    });
    return id;
  }

  /// Đưa trang trại lên server nếu nó mới chỉ có trên máy; gọi trước khi đẩy hàng đợi đồng bộ.
  /// Gọi lại nhiều lần vẫn đúng: server trả lại trang trại đã có khi trùng id và cùng chủ,
  /// và trên máy chỉ đánh dấu "đã có trên server" cùng lúc với việc đổi mã danh mục.
  Future<void> ensureUploaded(String farmId) async {
    final farm = await (_db.select(_db.farms)..where((t) => t.id.equals(farmId))).getSingleOrNull();
    if (farm == null || farm.serverVersion != null) return;
    final created = await _api.post('/farms', body: {'id': farm.id, 'name': farm.name});
    final catalog = await _api.get('/farms/$farmId/catalog');
    await _db.transaction(() async {
      final before = await (_db.select(_db.catalogItems)..where((t) => t.farmId.equals(farmId))).get();
      await _catalog.applyCatalog(farmId, catalog);
      final after = await (_db.select(_db.catalogItems)..where((t) => t.farmId.equals(farmId))).get();
      String key(db.CatalogItem c) => '${c.kind}:${c.code ?? c.name}';
      final serverIds = {for (final c in after) key(c): c.id};
      await _replaceIds(farmId, {for (final c in before) c.id: ?serverIds[key(c)]});
      await (_db.update(_db.farms)..where((t) => t.id.equals(farmId))).write(db.FarmsCompanion(
        name: Value(created['name'] as String? ?? farm.name),
        role: Value(created['role'] as String? ?? farm.role),
        serverVersion: Value((created['version'] as num?)?.toInt() ?? 0),
      ));
    });
  }

  /// Đổi id danh mục tạo trên máy sang id của server trong mọi dữ liệu đã ghi.
  /// Id là UUID nên thay thẳng trong chuỗi JSON là an toàn.
  Future<void> _replaceIds(String farmId, Map<String, String> ids) async {
    String swap(String s) {
      for (final e in ids.entries) {
        s = s.replaceAll(e.key, e.value);
      }
      return s;
    }

    for (final o in await (_db.select(_db.syncOutbox)..where((t) => t.farmId.equals(farmId))).get()) {
      final p = swap(o.payload);
      if (p == o.payload) continue;
      await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(o.seq)))
          .write(db.SyncOutboxCompanion(payload: Value(p)));
    }
    for (final a in await (_db.select(_db.activities)..where((t) => t.farmId.equals(farmId))).get()) {
      final p = swap(a.payload);
      if (p == a.payload) continue;
      await (_db.update(_db.activities)..where((t) => t.id.equals(a.id))).write(db.ActivitiesCompanion(payload: Value(p)));
    }
    for (final r in await (_db.select(_db.ledgerRecords)..where((t) => t.farmId.equals(farmId))).get()) {
      final p = swap(r.data);
      if (p == r.data) continue;
      await (_db.update(_db.ledgerRecords)..where((t) => t.id.equals(r.id))).write(db.LedgerRecordsCompanion(data: Value(p)));
    }
    for (final e in ids.entries) {
      await (_db.update(_db.products)..where((t) => t.farmId.equals(farmId) & t.categoryId.equals(e.key)))
          .write(db.ProductsCompanion(categoryId: Value(e.value)));
    }
  }
}

extension LocalFarms on db.AppDatabase {
  /// Trang trại mới chỉ có trên máy này.
  Future<bool> isLocalFarm(String farmId) async {
    final f = await (select(farms)..where((t) => t.id.equals(farmId))).getSingleOrNull();
    return f != null && f.serverVersion == null;
  }

  /// Trên máy còn dữ liệu của một tài khoản (vd. phiên đăng nhập hết hạn, chưa đăng nhập lại).
  Future<bool> hasAccountData() async =>
      (await (select(farms)..where((t) => t.serverVersion.isNotNull())..limit(1)).get()).isNotEmpty;

  /// Body các phiếu nhập kho đã lưu trên máy mà chưa lên server.
  Future<List<SyncOutboxPurchase>> localPurchases(String farmId) async {
    final ops =
        await (select(syncOutbox)
              ..where((t) =>
                  t.farmId.equals(farmId) &
                  t.entityType.equals('purchase') &
                  t.operation.equals('CREATE') &
                  t.state.isNotValue('DONE'))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    return [
      for (final o in ops) (seq: o.seq, id: o.entityId, body: (jsonDecode(o.payload) as Map)['body'] as Map<String, dynamic>),
    ];
  }

  /// Các lần kiểm kê đã ghi trên máy mà chưa lên server, theo thứ tự ghi.
  Future<List<Map<String, dynamic>>> localStockCounts(String farmId) async {
    final ops =
        await (select(syncOutbox)
              ..where((t) => t.farmId.equals(farmId) & t.entityType.equals('stock_count') & t.state.isNotValue('DONE'))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    return [for (final o in ops) (jsonDecode(o.payload) as Map)['body'] as Map<String, dynamic>];
  }
}

typedef SyncOutboxPurchase = ({int seq, String id, Map<String, dynamic> body});
