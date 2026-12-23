import 'dart:convert';

import '../../../core/util/formatters.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../../catalog/domain/catalog.dart';
import '../domain/activity.dart';

/// Hoạt động canh tác offline-first (WF-07, WF-25).
class ActivityRepository {
  ActivityRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  Stream<List<ActivityEntry>> watch(String farmId, {String? orchardId, String? typeCode, String? status, String? from, String? to, int limit = 100}) {
    final q = _db.select(_db.activities)
      ..where((t) => t.farmId.equals(farmId) & t.status.isNotValue('CANCELLED'))
      ..orderBy([(t) => OrderingTerm.desc(t.performedOn), (t) => OrderingTerm.desc(t.localUpdatedAt)])
      ..limit(limit);
    if (orchardId != null) {
      q.where((t) => t.orchardIds.like('%"$orchardId"%'));
    }
    if (typeCode != null) q.where((t) => t.typeCode.equals(typeCode));
    if (status != null) q.where((t) => t.status.equals(status));
    if (from != null) q.where((t) => t.performedOn.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.performedOn.isSmallerOrEqualValue(to));
    return q.watch().map((rows) => rows.map(_toEntry).toList());
  }

  Future<ActivityEntry?> findById(String id) async {
    final row = await (_db.select(_db.activities)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toEntry(row);
  }

  /// Lưu hoạt động trên máy và đưa vào hàng đợi. confirm=true là "Lưu & xác nhận".
  Future<String> save(String farmId, ActivityDraft d, {required bool confirm}) async {
    final id = const Uuid().v4();
    final body = d.toJson(id, confirm: confirm);
    await _db.transaction(() async {
      await _db
          .into(_db.activities)
          .insert(
            db.ActivitiesCompanion.insert(
              id: id,
              farmId: farmId,
              typeCode: d.activityTypeCode,
              typeName: d.activityTypeName,
              performedOn: d.performedOn,
              status: confirm ? 'CONFIRMED' : 'DRAFT',
              orchardIds: jsonEncode(d.orchardIds),
              orchardNames: d.placeLabel,
              summary: Value(_summary(d)),
              provisionalCost: Value(d.provisionalCost.toStringAsFixed(0)),
              payload: Value(jsonEncode(body)),
              syncState: Value(SyncState.pending.code),
            ),
          );
      // Trừ tạm tồn kho trên máy để form sau hiển thị đúng "Tồn sau".
      if (confirm) await _deductStock(d);
      await _db.enqueue(
        farmId: farmId,
        entityType: 'activity',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/activities',
        body: body,
      );
    });
    return id;
  }

  /// Sửa bản nháp. Bản chưa lên server: thay body thao tác tạo đang chờ; bản đã lên: PUT kèm version.
  /// confirm=true là sửa xong xác nhận luôn (server chỉ cho sửa bản nháp).
  Future<void> update(String farmId, String id, ActivityDraft d, {required bool confirm}) async {
    final body = d.toJson(id, confirm: confirm);
    await _db.transaction(() async {
      final row = await (_db.select(_db.activities)..where((t) => t.id.equals(id))).getSingle();
      await (_db.update(_db.activities)..where((t) => t.id.equals(id))).write(db.ActivitiesCompanion(
        typeCode: Value(d.activityTypeCode),
        typeName: Value(d.activityTypeName),
        performedOn: Value(d.performedOn),
        status: Value(confirm ? 'CONFIRMED' : 'DRAFT'),
        orchardIds: Value(jsonEncode(d.orchardIds)),
        orchardNames: Value(d.placeLabel),
        summary: Value(_summary(d)),
        provisionalCost: Value(d.provisionalCost.toStringAsFixed(0)),
        totalCost: const Value(null),
        payload: Value(jsonEncode(body)),
        syncState: Value(SyncState.pending.code),
        localUpdatedAt: Value(DateTime.now()),
      ));
      if (confirm) await _deductStock(d);
      await _db.enqueueEdit(
        farmId: farmId,
        entityType: 'activity',
        entityId: id,
        path: '/farms/$farmId/activities/$id',
        body: body,
        baseVersion: row.serverVersion,
      );
    });
  }

  /// Dữ liệu để mở form sửa, cùng dạng body gửi server. Bản ghi trên máy có sẵn; bản người khác ghi
  /// (về máy qua đồng bộ, không có body) thì hỏi server. Trả về null nếu không lấy được (mất mạng).
  Future<Map<String, dynamic>?> editPayload(String farmId, String id) async {
    final row = await (_db.select(_db.activities)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final local = jsonDecode(row.payload) as Map<String, dynamic>;
    final base = {'activity_type_code': row.typeCode, 'performed_on': row.performedOn};
    if (local.isNotEmpty) return {...local, ...base};
    try {
      final a = await _api.get('/farms/$farmId/activities/$id');
      return {...a, ...base};
    } catch (_) {
      return null;
    }
  }

  Future<void> _deductStock(ActivityDraft d) async {
    for (final p in d.products) {
      await _db.customUpdate(
        'UPDATE products SET stock_qty = CAST(CAST(stock_qty AS REAL) - ? AS TEXT) WHERE id = ?',
        variables: [Variable.withReal(p.baseQuantity), Variable.withString(p.productId)],
        updates: {_db.products},
      );
    }
  }

  /// Xác nhận bản nháp (quản lý/chủ). Trên máy đổi trạng thái ngay, server xuất kho và ghi chi phí khi đồng bộ.
  Future<void> confirm(String farmId, String id) => _action(farmId, id, 'confirm', 'CONFIRMED', const {});

  /// Hủy hoạt động ghi sai. Bản đã xác nhận cần lý do; server gỡ xuất kho và chi phí.
  Future<void> cancel(String farmId, String id, {String? reason}) =>
      _action(farmId, id, 'cancel', 'CANCELLED', {if (reason != null && reason.isNotEmpty) 'reason': reason});

  Future<void> _action(String farmId, String id, String action, String status, Map<String, dynamic> body) =>
      _db.transaction(() async {
        await (_db.update(_db.activities)..where((t) => t.id.equals(id))).write(db.ActivitiesCompanion(
          status: Value(status),
          syncState: Value(SyncState.pending.code),
          localUpdatedAt: Value(DateTime.now()),
        ));
        await _db.enqueue(
          farmId: farmId,
          entityType: 'activity',
          entityId: id,
          operation: 'ACTION',
          path: '/farms/$farmId/activities/$id/$action',
          body: body,
        );
      });

  /// Dòng tóm tắt vật tư của các hoạt động mới nhất, để biết sản phẩm nào vừa dùng.
  Stream<List<String>> watchRecentSummaries(String farmId) =>
      (_db.select(_db.activities)
            ..where((t) => t.farmId.equals(farmId) & t.status.equals('CANCELLED').not() & t.summary.equals('').not())
            ..orderBy([(t) => OrderingTerm.desc(t.performedOn), (t) => OrderingTerm.desc(t.localUpdatedAt)])
            ..limit(30))
          .watch()
          .map((rows) => [for (final r in rows) r.summary]);

  /// Bản gần nhất cùng loại để "Lặp lại lần trước"; null nếu chưa ghi lần nào.
  /// Bản đồng bộ về từ phiên bản app cũ không kèm nội dung chi tiết nên phải hỏi server: lúc đó ném [ApiException]
  /// khi không có mạng, để người dùng không bị báo nhầm là chưa từng ghi.
  Future<Map<String, dynamic>?> lastPayload(String farmId, String typeCode) async {
    final row =
        await (_db.select(_db.activities)
              ..where((t) => t.farmId.equals(farmId) & t.typeCode.equals(typeCode) & t.status.equals('CANCELLED').not())
              ..orderBy([(t) => OrderingTerm.desc(t.performedOn), (t) => OrderingTerm.desc(t.localUpdatedAt)])
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    final local = jsonDecode(row.payload) as Map<String, dynamic>;
    return local.isNotEmpty ? local : _api.get('/farms/$farmId/activities/${row.id}');
  }

  Future<void> pull(String farmId) async {
    final res = await _api.get('/farms/$farmId/activities', query: {'limit': '100'});
    final items = (res['items'] as List? ?? []).cast<Map<String, dynamic>>();
    await _db.transaction(() async {
      for (final a in items) {
        await saveServerActivity(a);
      }
    });
  }

  Future<void> saveServerActivity(Map<String, dynamic> a) async {
    final local = await (_db.select(_db.activities)..where((t) => t.id.equals(a['id'] as String))).getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    final targets = (a['targets'] as List? ?? []).cast<Map<String, dynamic>>();
    final products = (a['products'] as List? ?? []).cast<Map<String, dynamic>>();
    final summary = products.map((p) => '${p['product_name']} ${_trim(p['quantity'])} ${unitLabel(p['unit_code'] as String?)}').join(' · ');
    await _db
        .into(_db.activities)
        .insertOnConflictUpdate(
          db.ActivitiesCompanion.insert(
            id: a['id'] as String,
            farmId: a['farm_id'] as String,
            typeCode: a['activity_type_code'] as String,
            typeName: a['activity_type_name'] as String,
            performedOn: a['performed_on'] as String,
            status: a['status'] as String,
            orchardIds: jsonEncode(targets.map((t) => t['orchard_id']).toSet().toList()),
            orchardNames: targetsLabel([
              for (final t in targets)
                (orchardId: '${t['orchard_id']}', orchard: '${t['orchard_name'] ?? ''}', block: t['block_name'] as String?),
            ]),
            summary: Value(summary.isEmpty ? (a['notes'] as String? ?? '') : summary),
            totalCost: Value(a['total_cost_vnd'] as String?),
            // Bản máy chủ dùng cùng tên trường với body của form: giữ body cũ trên máy thì lần sửa sau mở ra
            // nội dung cũ khi máy khác đã sửa.
            payload: Value(jsonEncode(a)),
            serverVersion: Value((a['version'] as num?)?.toInt()),
            syncState: Value(SyncState.synced.code),
          ),
        );
  }

  static String _trim(Object? v) {
    final n = num.tryParse('$v');
    if (n == null) return '$v';
    return n == n.roundToDouble() ? n.toInt().toString() : '$n';
  }

  String _summary(ActivityDraft d) {
    final parts = d.products.map((p) => '${p.productName} ${_trim(p.quantity)} ${unitLabel(p.unitCode)}').toList();
    if (parts.isEmpty && d.notes != null) parts.add(d.notes!);
    return parts.join(' · ');
  }

  ActivityEntry _toEntry(db.Activity r) => ActivityEntry(
    id: r.id,
    typeCode: r.typeCode,
    typeName: r.typeName,
    performedOn: r.performedOn,
    status: r.status,
    orchardIds: (jsonDecode(r.orchardIds) as List).cast<String>(),
    orchardNames: r.orchardNames,
    summary: r.summary,
    syncState: SyncState.fromCode(r.syncState),
    totalCost: r.totalCost == null ? null : double.tryParse(r.totalCost!),
    provisionalCost: r.provisionalCost == null ? null : double.tryParse(r.provisionalCost!),
  );
}

/// Sản phẩm có trong các dòng tóm tắt ("Aliette 80WP 300 g · Kali đỏ 2 bao"), theo thứ tự xuất hiện.
/// Đọc từ tóm tắt vì bản ghi về máy qua đồng bộ không kèm danh sách sản phẩm.
List<String> recentProductIds(List<String> summaries, List<ProductInfo> products) {
  // Tên dài trước: "Kali đỏ" không bị nhận nhầm là "Kali".
  final byLength = [...products]..sort((a, b) => b.name.length.compareTo(a.name.length));
  final out = <String>{};
  for (final s in summaries) {
    for (final part in s.split(' · ')) {
      final p = byLength.where((p) => part.startsWith('${p.name} ')).firstOrNull;
      if (p != null) out.add(p.id);
    }
  }
  return out.toList();
}
