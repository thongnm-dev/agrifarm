import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/sync/outbox.dart';
import '../../catalog/domain/catalog.dart';

/// Kiểm kê kho: người dùng nhập số đếm được, server ghi phần chênh lệch thành bút toán điều chỉnh.
class StockCountRepository {
  StockCountRepository(this._db);

  final db.AppDatabase _db;

  /// [counted] và [current] theo đơn vị gốc. [current] là tồn trên sổ của kho đang đếm.
  Future<void> save({
    required String farmId,
    required ProductInfo product,
    required double counted,
    required double current,
    required String countedOn,
    required String reason,
    String? warehouseId,
  }) => _db.transaction(() async {
    final diff = double.parse((counted - current).toStringAsFixed(6));
    // Sửa tạm tồn trên máy cho tới khi đồng bộ.
    await _db.customUpdate(
      'UPDATE products SET stock_qty = CAST(ROUND(CAST(stock_qty AS REAL) + ?, 6) AS TEXT) WHERE id = ?',
      variables: [Variable.withReal(diff), Variable.withString(product.id)],
      updates: {_db.products},
    );
    await _db.enqueue(
      farmId: farmId,
      entityType: 'stock_count',
      entityId: const Uuid().v4(),
      operation: OutboxOps.create,
      path: '/farms/$farmId/stock-counts',
      body: {
        'product_id': product.id,
        'warehouse_id': warehouseId,
        'counted_on': countedOn,
        'counted_quantity': '$counted',
        'reason': reason,
        // Ba trường dưới chỉ dùng trên máy: tên hiện ở màn đồng bộ, chênh lệch cho sổ khi chưa đăng nhập.
        'name': product.name,
        'unit_code': product.baseUnitCode,
        'local_diff': diff,
      },
    );
  });
}
