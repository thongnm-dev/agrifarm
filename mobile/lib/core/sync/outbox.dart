import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';

/// Thao tác chờ đẩy lên server. `path` là đường dẫn REST tương đối với /api/v1.
abstract final class OutboxOps {
  static const create = 'CREATE';
  static const update = 'UPDATE';

  /// Lệnh trên bản ghi đã có (xác nhận, hủy, chốt); không tạo hay thay nội dung bản ghi.
  static const action = 'ACTION';
}

extension OutboxWriter on AppDatabase {
  Future<void> enqueue({
    required String farmId,
    required String entityType,
    required String entityId,
    required String operation,
    required String path,
    required Map<String, dynamic> body,
    String method = 'POST',
    int? baseVersion,
  }) {
    return into(syncOutbox).insert(SyncOutboxCompanion.insert(
      farmId: farmId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payload: jsonEncode({'method': method, 'path': path, 'body': body, 'base_version': ?baseVersion}),
      idempotencyKey: const Uuid().v4(),
    ));
  }

  /// Sửa một bản ghi đã lưu. Nếu thao tác tạo/sửa của bản này chưa đẩy được thì ghép vào body của thao tác đó
  /// (bản chưa lên server không có version để PUT, và tránh gửi hai lần sửa cùng base_version);
  /// ngược lại thêm một PUT kèm base_version.
  Future<void> enqueueEdit({
    required String farmId,
    required String entityType,
    required String entityId,
    required String path,
    required Map<String, dynamic> body,
    int? baseVersion,
  }) async {
    // Cùng bản ghi còn có thể chờ thao tác khác đi bằng POST (ghi thanh toán, xác nhận): chỉ ghép vào
    // đúng thao tác tạo (/sales) hoặc sửa (/sales/:id) của bản ghi này.
    final createPath = path.substring(0, path.lastIndexOf('/'));
    final candidates = await (select(syncOutbox)
          ..where((o) =>
              o.entityType.equals(entityType) &
              o.entityId.equals(entityId) &
              o.state.isIn(const ['PENDING', 'FAILED', 'CONFLICT']) &
              o.operation.isIn(const [OutboxOps.create, OutboxOps.update]))
          ..orderBy([(o) => OrderingTerm.desc(o.seq)]))
        .get();
    for (final pending in candidates) {
      final p = jsonDecode(pending.payload) as Map<String, dynamic>;
      if (p['path'] != path && p['path'] != createPath) continue;
      p['body'] = {...(p['body'] as Map<String, dynamic>), ...body};
      // Lần gửi trước bị từ chối: nội dung vừa sửa được gửi lại (op_id mới, vì máy chủ nhớ lỗi theo op_id).
      // Đang xung đột: chỉ cập nhật bản trên máy, người dùng vẫn phải chọn giữ bản nào.
      final resend = pending.state == 'FAILED';
      await (update(syncOutbox)..where((o) => o.seq.equals(pending.seq))).write(SyncOutboxCompanion(
        payload: Value(jsonEncode(p)),
        state: resend ? const Value('PENDING') : const Value.absent(),
        lastError: resend ? const Value(null) : const Value.absent(),
        idempotencyKey: resend ? Value(const Uuid().v4()) : const Value.absent(),
      ));
      return;
    }
    await enqueue(
      farmId: farmId,
      entityType: entityType,
      entityId: entityId,
      operation: OutboxOps.update,
      method: 'PUT',
      path: path,
      body: body,
      baseVersion: baseVersion,
    );
  }

  Stream<List<SyncOutboxData>> watchOpenOutbox() => (select(syncOutbox)
        ..where((t) => t.state.isNotValue('DONE'))
        ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
      .watch();
}
