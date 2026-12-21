import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' as db;
import 'local_books.dart';
import 'local_farm.dart';

/// Trả lời các request mà màn hình vẫn dùng khi không đăng nhập, bằng số liệu tính trên máy.
/// Request không có ở đây là tính năng cần tài khoản (thời tiết, cảm biến, thành viên, ...).
class GuestApi {
  GuestApi(this._db);

  final db.AppDatabase _db;

  static final _farmPath = RegExp(r'^/farms/([^/]+)/(.+)$');

  Future<Map<String, dynamic>?> handle(String method, String path, Map<String, dynamic> query) async {
    final m = _farmPath.firstMatch(path);
    if (m == null) return null;
    final farmId = m.group(1)!;
    final parts = m.group(2)!.split('/');
    final orchardId = query['orchard_id'] as String?;
    Future<LocalBooks> books() => LocalBooks.load(_db, farmId);
    Future<LocalScope> scope(LocalBooks b) async => b.scope(query['period'] as String? ?? 'season', orchardId: orchardId);

    switch ((method, parts)) {
      case ('GET', ['dashboard']):
        return (await books()).dashboard(orchardId: orchardId, chart: query['chart'] as String? ?? '6m');
      case ('GET', ['finance', 'summary']):
        final b = await books();
        return b.summary(await scope(b));
      case ('GET', ['finance', 'report']):
        final b = await books();
        return b.report(await scope(b));
      case ('GET', ['reports', 'orchards']):
        final b = await books();
        return {'items': b.orchardProfits(await scope(b))};
      case ('GET', ['products', final id, 'movements']):
        return {'items': (await books()).movements(id)};
      case ('GET', ['purchases']):
        return {'items': (await books()).purchases()};
      case ('GET', ['purchases', final id]):
        return (await books()).purchases().where((p) => p['id'] == id).firstOrNull;
      case ('POST', ['purchases', final id, 'confirm']):
        await _editPurchase(farmId, id, confirm: true);
        return const {};
      case ('POST', ['purchases', final id, 'cancel']):
        await _editPurchase(farmId, id, confirm: false);
        return const {};
    }
    return null;
  }

  /// Phiếu nhập chỉ nằm trong hàng đợi đồng bộ: xác nhận là sửa ngay thao tác tạo đang chờ, hủy là bỏ thao tác đó.
  Future<void> _editPurchase(String farmId, String id, {required bool confirm}) async {
    final p = (await _db.localPurchases(farmId)).where((p) => p.id == id).firstOrNull;
    if (p == null) return;
    if (!confirm) {
      await (_db.delete(_db.syncOutbox)..where((t) => t.seq.equals(p.seq))).go();
      return;
    }
    final op = await (_db.select(_db.syncOutbox)..where((t) => t.seq.equals(p.seq))).getSingle();
    final payload = jsonDecode(op.payload) as Map<String, dynamic>;
    payload['body'] = {...p.body, 'confirm': true};
    await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(p.seq)))
        .write(db.SyncOutboxCompanion(payload: Value(jsonEncode(payload))));
  }

  /// Ghi lại tồn kho, giá bình quân và chi phí hoạt động theo sổ trên máy (việc server làm sau mỗi lần đồng bộ).
  Future<void> refreshStock(String farmId) async {
    if (!await _db.isLocalFarm(farmId)) return;
    final books = await LocalBooks.load(_db, farmId);
    final costs = books.activityCosts();
    await _db.transaction(() async {
      for (final p in await (_db.select(_db.products)..where((t) => t.farmId.equals(farmId))).get()) {
        final s = books.stock[p.id] ?? (qty: 0.0, avgCost: 0.0);
        final qty = '${s.qty}', cost = '${s.avgCost}';
        if (double.tryParse(p.stockQty) == s.qty && double.tryParse(p.avgCost) == s.avgCost) continue;
        await (_db.update(_db.products)..where((t) => t.id.equals(p.id)))
            .write(db.ProductsCompanion(stockQty: Value(qty), avgCost: Value(cost)));
      }
      for (final a in await (_db.select(_db.activities)..where((t) => t.farmId.equals(farmId))).get()) {
        final cost = a.status == 'CONFIRMED' ? (costs[a.id] ?? 0).toStringAsFixed(0) : null;
        if (a.totalCost == cost) continue;
        await (_db.update(_db.activities)..where((t) => t.id.equals(a.id)))
            .write(db.ActivitiesCompanion(totalCost: Value(cost)));
      }
    });
  }
}
