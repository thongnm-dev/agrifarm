import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/sync/outbox.dart';

class PurchaseLineDraft {
  const PurchaseLineDraft({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitId,
    required this.unitCode,
    required this.unitPrice,
    required this.baseQuantity,
    this.lotCode,
    this.expiresOn,
    this.orderItemId,
  });

  final String productId;
  final String productName;
  final double quantity;
  final String unitId;
  final String unitCode;

  /// Đơn giá theo đơn vị đã chọn.
  final double unitPrice;
  final double baseQuantity;

  /// Lô hàng (tùy chọn): mã lô và hạn dùng yyyy-MM-dd.
  final String? lotCode;
  final String? expiresOn;

  /// Dòng đơn đặt hàng mà dòng này nhận; giữ lại khi sửa phiếu nháp.
  final String? orderItemId;

  double get amount => (quantity * unitPrice).roundToDouble();
}

/// Phiếu nhập kho (WF-24). Ghi vào hàng đợi; tồn kho và giá bình quân lấy lại từ server sau đồng bộ.
class PurchaseRepository {
  PurchaseRepository(this._db);

  final db.AppDatabase _db;

  Future<String> save({
    required String farmId,
    required String purchasedOn,
    required bool openingBalance,
    required List<PurchaseLineDraft> lines,
    String? supplierId,
    String? warehouseId,
    String? supplierName,
    bool onCredit = false,
    String? dueOn,
    required bool confirm,
  }) async {
    // Mua chịu cần nhà cung cấp để theo dõi công nợ; tồn đầu kỳ không mua chịu.
    assert(!onCredit || (supplierId != null && !openingBalance));
    final id = const Uuid().v4();
    await _db.transaction(() async {
      if (confirm) {
        // Cộng tạm vào tồn trên máy cho tới khi đồng bộ.
        for (final l in lines) {
          await _db.customUpdate(
            'UPDATE products SET stock_qty = CAST(CAST(stock_qty AS REAL) + ? AS TEXT) WHERE id = ?',
            variables: [Variable.withReal(l.baseQuantity), Variable.withString(l.productId)],
            updates: {_db.products},
          );
        }
      }
      await _db.enqueue(
        farmId: farmId,
        entityType: 'purchase',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/purchases',
        body: purchaseBody(
          id: id,
          purchasedOn: purchasedOn,
          openingBalance: openingBalance,
          lines: lines,
          supplierId: supplierId,
          warehouseId: warehouseId,
          supplierName: supplierName,
          onCredit: onCredit,
          dueOn: dueOn,
          confirm: confirm,
        ),
      );
    });
    return id;
  }

  /// Sửa phiếu nháp khi dùng app không đăng nhập: phiếu chỉ nằm trong hàng đợi, thay body thao tác tạo đang chờ.
  Future<void> updateLocal(String farmId, String id, Map<String, dynamic> body) => _db.enqueueEdit(
    farmId: farmId,
    entityType: 'purchase',
    entityId: id,
    path: '/farms/$farmId/purchases/$id',
    body: body,
  );
}

/// Body gửi máy chủ, dùng chung cho tạo mới và sửa phiếu nháp.
Map<String, dynamic> purchaseBody({
  required String id,
  required String purchasedOn,
  required bool openingBalance,
  required List<PurchaseLineDraft> lines,
  String? supplierId,
  String? warehouseId,
  String? supplierName,
  bool onCredit = false,
  String? dueOn,
  required bool confirm,
}) => {
  'id': id,
  'name': lines.map((l) => l.productName).join(', '),
  'purchased_on': purchasedOn,
  'is_opening_balance': openingBalance,
  'supplier_id': supplierId,
  'warehouse_id': warehouseId,
  'supplier_name': supplierName,
  // Mua chịu: tiền ra khi trả nhà cung cấp (sổ công nợ), không phải ngày nhập.
  'paid_on': openingBalance || onCredit ? null : purchasedOn,
  'on_credit': onCredit,
  'due_on': onCredit ? dueOn : null,
  'confirm': confirm,
  'items': [
    for (final l in lines)
      {
        'product_id': l.productId,
        'quantity': l.quantity.toString(),
        'unit_id': l.unitId,
        'unit_price': l.unitPrice.toStringAsFixed(0),
        'lot_code': l.lotCode,
        'expires_on': l.expiresOn,
        'order_item_id': ?l.orderItemId,
      },
  ],
};
