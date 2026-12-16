import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../domain/catalog.dart';

/// Danh mục, đơn vị và sản phẩm. Sản phẩm mới tạo được cả khi offline (WF-08).
class CatalogRepository {
  CatalogRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  Stream<List<CatalogEntry>> watchKind(String farmId, String kind) {
    final q = _db.select(_db.catalogItems)
      ..where((t) => t.farmId.equals(farmId) & t.kind.equals(kind))
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);
    return q.watch().map(
      (rows) => rows.map((r) => CatalogEntry(id: r.id, code: r.code, name: r.name, sortOrder: r.sortOrder)).toList(),
    );
  }

  Stream<List<UnitInfo>> watchUnits() => _db
      .select(_db.units)
      .watch()
      .map((rows) => rows.map((r) => UnitInfo(id: r.id, code: r.code, name: r.name, dimension: r.dimension)).toList());

  Stream<List<ProductInfo>> watchProducts(String farmId) {
    final q = _db.select(_db.products)
      ..where((t) => t.farmId.equals(farmId))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch().map((rows) => rows.map(toProduct).toList());
  }

  static ProductInfo toProduct(db.Product r) => ProductInfo(
    id: r.id,
    name: r.name,
    categoryId: r.categoryId,
    categoryCode: r.categoryCode,
    baseUnitId: r.baseUnitId,
    baseUnitCode: r.baseUnitCode,
    stockQty: double.tryParse(r.stockQty) ?? 0,
    avgCost: double.tryParse(r.avgCost) ?? 0,
    conversions: UnitConversion.listFromJson(r.conversionsJson),
    phiDays: r.phiDays,
    formulation: r.formulation,
    pendingSync: r.syncState != SyncState.synced.code,
  );

  /// Tạo sản phẩm trên máy; đơn vị gốc do người dùng chọn hoặc theo gợi ý.
  Future<String> createProduct({
    required String farmId,
    required String name,
    required String categoryId,
    required String? categoryCode,
    required UnitInfo baseUnit,
    String? formulation,
    String? activeIngredient,
    int? phiDays,
  }) async {
    final id = const Uuid().v4();
    final pesticide = categoryCode == 'PESTICIDE'
        ? {'formulation': formulation, 'active_ingredient': activeIngredient, 'phi_days': phiDays}
        : null;
    await _db.transaction(() async {
      await _db
          .into(_db.products)
          .insert(
            db.ProductsCompanion.insert(
              id: id,
              farmId: farmId,
              categoryId: categoryId,
              categoryCode: Value(categoryCode),
              name: name,
              baseUnitId: Value(baseUnit.id),
              baseUnitCode: Value(baseUnit.code),
              formulation: Value(formulation),
              activeIngredient: Value(activeIngredient),
              phiDays: Value(phiDays),
              syncState: Value(SyncState.pending.code),
            ),
          );
      await _db.enqueue(
        farmId: farmId,
        entityType: 'product',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/products',
        body: {'id': id, 'name': name, 'category_id': categoryId, 'base_unit_id': baseUnit.id, 'pesticide': pesticide},
      );
    });
    return id;
  }

  /// Kéo danh mục, đơn vị và sản phẩm (kèm tồn kho, giá bình quân) từ server.
  Future<void> pull(String farmId) async {
    final cat = await _api.get('/farms/$farmId/catalog');
    final prods = await _api.get('/farms/$farmId/products');
    await _db.transaction(() async {
      await applyCatalog(farmId, cat);
      for (final p in (prods['items'] as List? ?? []).cast<Map<String, dynamic>>()) {
        await saveServerProduct(p);
      }
    });
  }

  /// Thay danh mục trên máy bằng bản của server (GET /catalog).
  Future<void> applyCatalog(String farmId, Map<String, dynamic> cat) async {
    await (_db.delete(_db.catalogItems)..where((t) => t.farmId.equals(farmId))).go();
    Future<void> put(String key, String kind) async {
      for (final it in (cat[key] as List? ?? []).cast<Map<String, dynamic>>()) {
        await _db
            .into(_db.catalogItems)
            .insertOnConflictUpdate(
              db.CatalogItemsCompanion.insert(
                id: it['id'] as String,
                farmId: farmId,
                kind: kind,
                code: Value(it['code'] as String?),
                name: it['name'] as String,
                sortOrder: Value((it['sort_order'] as num?)?.toInt() ?? 0),
              ),
            );
      }
    }

    await put('activity_types', 'activity_type');
    await put('growth_stage_templates', 'growth_stage');
    await put('product_categories', 'product_category');
    await put('harvest_grades', 'harvest_grade');
    for (final u in (cat['units'] as List? ?? []).cast<Map<String, dynamic>>()) {
      await _db
          .into(_db.units)
          .insertOnConflictUpdate(
            db.UnitsCompanion.insert(
              id: u['id'] as String,
              code: u['code'] as String,
              name: u['name'] as String,
              dimension: u['dimension'] as String,
              toCanonical: Value(u['to_canonical'] as String?),
            ),
          );
    }
  }

  Future<void> saveServerProduct(Map<String, dynamic> p) async {
    final local = await (_db.select(_db.products)..where((t) => t.id.equals(p['id'] as String))).getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    final pest = p['pesticide'] as Map<String, dynamic>?;
    await _db
        .into(_db.products)
        .insertOnConflictUpdate(
          db.ProductsCompanion.insert(
            id: p['id'] as String,
            farmId: p['farm_id'] as String,
            categoryId: p['category_id'] as String,
            categoryCode: Value(p['category_code'] as String?),
            name: p['name'] as String,
            baseUnitId: Value(p['base_unit_id'] as String?),
            baseUnitCode: Value(p['base_unit_code'] as String?),
            stockQty: Value('${p['stock_qty'] ?? '0'}'),
            avgCost: Value('${p['avg_cost'] ?? '0'}'),
            conversionsJson: Value(jsonEncode(p['conversions'] ?? [])),
            formulation: Value(pest?['formulation'] as String?),
            activeIngredient: Value(pest?['active_ingredient'] as String?),
            phiDays: Value((pest?['phi_days'] as num?)?.toInt()),
            serverVersion: Value((p['version'] as num?)?.toInt()),
            syncState: Value(SyncState.synced.code),
          ),
        );
  }
}
