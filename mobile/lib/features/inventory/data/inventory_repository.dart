import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/domain/finance.dart';

/// Kho nâng cao (Phase 2): nhiều kho, lô/hạn dùng, chuyển kho, đơn đặt hàng.
/// Danh sách kho được lưu bản gần nhất để chọn kho khi mất mạng; các thao tác khác cần mạng.
class InventoryRepository {
  InventoryRepository(this._api, this._finance);

  final ApiClient _api;
  final FinanceRepository _finance;

  Future<List<Map<String, dynamic>>> warehouses(String farmId) async {
    final c = await _finance.cachedGet('warehouses:$farmId', '/farms/$farmId/warehouses');
    return (c?.value['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> saveWarehouse(
    String farmId, {
    String? id,
    required String name,
    String? orchardId,
    bool archived = false,
    int version = 0,
  }) {
    final body = {'name': name.trim(), 'orchard_id': orchardId, 'archived': archived, 'version': version};
    return id == null
        ? _api.post('/farms/$farmId/warehouses', body: {'id': const Uuid().v4(), ...body})
        : _api.put('/farms/$farmId/warehouses/$id', body: body);
  }

  /// Thẻ kho của một vật tư: các lần nhập, xuất dùng, kiểm kê, chuyển kho (mới nhất trước, cần mạng).
  Future<List<Map<String, dynamic>>> movements(String farmId, String productId) async {
    final res = await _api.get('/farms/$farmId/products/$productId/movements');
    return (res['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> stock(String farmId, String warehouseId) =>
      _api.get('/farms/$farmId/stock', query: {'warehouse_id': warehouseId});

  Future<List<Map<String, dynamic>>> lots(String farmId, {String? warehouseId, String? productId, int? expiringDays}) async {
    final res = await _api.get(
      '/farms/$farmId/stock/lots',
      query: {
        'warehouse_id': ?warehouseId,
        'product_id': ?productId,
        if (expiringDays != null) 'expiring_within_days': '$expiringDays',
      },
    );
    return (res['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> transfer(
    String farmId, {
    required String transferredOn,
    required String fromWarehouseId,
    required String toWarehouseId,
    required String productId,
    required double baseQuantity,
    String? lotId,
    String? notes,
  }) => _api.post(
    '/farms/$farmId/stock-transfers',
    body: {
      'id': const Uuid().v4(),
      'transferred_on': transferredOn,
      'from_warehouse_id': fromWarehouseId,
      'to_warehouse_id': toWarehouseId,
      'notes': notes,
      'items': [
        {'product_id': productId, 'quantity': baseQuantity.toString(), 'lot_id': lotId},
      ],
    },
  );

  /// Phiếu nhập kho gần đây (đọc trực tiếp từ server, cần mạng).
  Future<List<Map<String, dynamic>>> purchases(String farmId) async {
    final res = await _api.get('/farms/$farmId/purchases');
    return (res['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> purchase(String farmId, String id) => _api.get('/farms/$farmId/purchases/$id');

  /// Xác nhận phiếu nhập nháp: server cộng kho và tính lại giá bình quân.
  Future<Map<String, dynamic>> confirmPurchase(String farmId, String id) =>
      _api.post('/farms/$farmId/purchases/$id/confirm');

  /// Sửa phiếu nhập nháp (cần mạng như xác nhận và hủy). [body] kèm version của bản đang sửa.
  Future<Map<String, dynamic>> updatePurchase(String farmId, String id, Map<String, dynamic> body) =>
      _api.put('/farms/$farmId/purchases/$id', body: body);

  Future<Map<String, dynamic>> cancelPurchase(String farmId, String id) =>
      _api.post('/farms/$farmId/purchases/$id/cancel');

  Future<List<Map<String, dynamic>>> orders(String farmId, {String? status}) async {
    final res = await _api.get('/farms/$farmId/purchase-orders', query: {'status': ?status});
    return (res['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> order(String farmId, String id) => _api.get('/farms/$farmId/purchase-orders/$id');

  Future<Map<String, dynamic>> createOrder(
    String farmId, {
    required String supplierId,
    required String orderedOn,
    String? expectedOn,
    String? warehouseId,
    String? notes,
    required List<OrderLineDraft> lines,
    required bool confirm,
  }) => _api.post(
    '/farms/$farmId/purchase-orders',
    body: {
      'id': const Uuid().v4(),
      'supplier_id': supplierId,
      'ordered_on': orderedOn,
      'expected_on': expectedOn,
      'warehouse_id': warehouseId,
      'notes': notes,
      'confirm': confirm,
      'items': [for (final l in lines) l.toJson()],
    },
  );

  /// Đánh dấu đơn nháp là đã đặt: gửi lại nội dung đơn với confirm = true.
  Future<Map<String, dynamic>> markOrdered(String farmId, Map<String, dynamic> o) => _api.put(
    '/farms/$farmId/purchase-orders/${o['id']}',
    body: {
      'supplier_id': o['supplier_id'],
      'ordered_on': o['ordered_on'],
      'expected_on': o['expected_on'],
      'warehouse_id': o['warehouse_id'],
      'notes': o['notes'],
      'version': o['version'],
      'confirm': true,
      'items': [
        for (final it in (o['items'] as List).cast<Map>())
          {
            'product_id': it['product_id'],
            'quantity': '${it['quantity']}',
            'unit_id': it['unit_id'],
            'unit_price': '${it['unit_price']}',
          },
      ],
    },
  );

  Future<Map<String, dynamic>> cancelOrder(String farmId, String id) =>
      _api.post('/farms/$farmId/purchase-orders/$id/cancel');

  /// Nhận hàng: tạo phiếu nhập đã xác nhận (tồn kho, tiền mua hoặc công nợ nếu mua chịu).
  Future<Map<String, dynamic>> receive(
    String farmId,
    String orderId, {
    required String receivedOn,
    required Map<String, double> quantities, // order_item_id → số lượng theo đơn vị của dòng
    bool onCredit = false,
    String? dueOn,
  }) => _api.post(
    '/farms/$farmId/purchase-orders/$orderId/receive',
    body: {
      'id': const Uuid().v4(),
      'received_on': receivedOn,
      'on_credit': onCredit,
      'due_on': onCredit ? dueOn : null,
      'items': [
        for (final e in quantities.entries)
          if (e.value > 0) {'order_item_id': e.key, 'quantity': e.value.toString()},
      ],
    },
  );
}

class OrderLineDraft {
  const OrderLineDraft({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitId,
    required this.unitCode,
    required this.unitPrice,
  });

  final String productId;
  final String productName;
  final double quantity;
  final String unitId;
  final String unitCode;
  final double unitPrice;

  double get amount => (quantity * unitPrice).roundToDouble();

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'quantity': quantity.toString(),
    'unit_id': unitId,
    'unit_price': unitPrice.toStringAsFixed(0),
  };
}

String orderStatusLabel(String? s) => switch (s) {
  'DRAFT' => 'Nháp',
  'ORDERED' => 'Đã đặt',
  'PARTIAL' => 'Nhận một phần',
  'RECEIVED' => 'Đã nhận đủ',
  'CANCELLED' => 'Đã hủy',
  _ => s ?? '',
};

/// Nhãn hạn dùng: "Hết hạn 3 ngày trước", "Còn 15 ngày".
String expiryLabel(Object? daysLeft) {
  final d = (daysLeft as num?)?.toInt();
  if (d == null) return 'Không có hạn dùng';
  if (d < 0) return 'Đã hết hạn ${-d} ngày';
  if (d == 0) return 'Hết hạn hôm nay';
  return 'Còn $d ngày';
}

bool isExpiringSoon(Object? daysLeft, {int within = 30}) {
  final d = (daysLeft as num?)?.toInt();
  return d != null && d <= within;
}

double qtyOf(Object? v) => money(v);
