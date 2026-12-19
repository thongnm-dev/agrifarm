import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../domain/task.dart';

/// Việc cần làm, offline-first như hoạt động (ADR-016): ghi vào Drift, đưa thao tác vào hàng đợi, đồng bộ sau.
class TaskRepository {
  TaskRepository(this._db);

  final db.AppDatabase _db;

  /// Việc đang mở, sắp theo hạn. [orchardId] lọc theo vườn (kèm việc chung cả trang trại nếu [includeFarmWide]).
  Stream<List<FarmTask>> watchOpen(String farmId, {String? orchardId, bool includeFarmWide = true, String? until}) {
    final q = _db.select(_db.tasks)
      ..where((t) => t.farmId.equals(farmId) & t.status.equals('OPEN'))
      ..orderBy([
        (t) => OrderingTerm.asc(t.dueOn),
        (t) => OrderingTerm(expression: t.dueTime, nulls: NullsOrder.last),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (orchardId != null) {
      q.where((t) => includeFarmWide ? (t.orchardId.equals(orchardId) | t.orchardId.isNull()) : t.orchardId.equals(orchardId));
    }
    if (until != null) q.where((t) => t.dueOn.isSmallerOrEqualValue(until));
    return q.watch().map((rows) => rows.map(_toTask).toList());
  }

  Stream<List<FarmTask>> watchClosed(String farmId, {int limit = 100}) {
    final q = _db.select(_db.tasks)
      ..where((t) => t.farmId.equals(farmId) & t.status.isNotValue('OPEN'))
      ..orderBy([(t) => OrderingTerm.desc(t.dueOn), (t) => OrderingTerm.desc(t.doneAt)])
      ..limit(limit);
    return q.watch().map((rows) => rows.map(_toTask).toList());
  }

  Stream<FarmTask?> watchOne(String id) =>
      (_db.select(_db.tasks)..where((t) => t.id.equals(id))).watchSingleOrNull().map((r) => r == null ? null : _toTask(r));

  Future<String> create(String farmId, TaskDraft d) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await _db.into(_db.tasks).insert(db.TasksCompanion.insert(
            id: id,
            farmId: farmId,
            title: d.title,
            dueOn: d.dueOn,
            dueTime: Value(d.dueTime),
            orchardId: Value(d.orchardId),
            orchardName: Value(d.orchardName),
            activityTypeCode: Value(d.activityTypeCode),
            activityTypeName: Value(d.activityTypeName),
            repeatDays: Value(d.repeatDays),
            assigneeId: Value(d.assigneeId),
            assigneeName: Value(d.assigneeName),
            notes: Value(d.notes),
            syncState: Value(SyncState.pending.code),
          ));
      await _db.enqueue(
        farmId: farmId,
        entityType: 'task',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/tasks',
        body: {'id': id, ...d.toJson()},
      );
    });
    return id;
  }

  /// Sửa việc; gộp vào thao tác tạo/sửa đang chờ nếu có (không gửi hai lần sửa với cùng base_version).
  Future<void> update(FarmTask t, TaskDraft d) async {
    await _db.transaction(() async {
      await (_db.update(_db.tasks)..where((r) => r.id.equals(t.id))).write(db.TasksCompanion(
            title: Value(d.title),
            dueOn: Value(d.dueOn),
            dueTime: Value(d.dueTime),
            orchardId: Value(d.orchardId),
            orchardName: Value(d.orchardName),
            activityTypeCode: Value(d.activityTypeCode),
            activityTypeName: Value(d.activityTypeName),
            repeatDays: Value(d.repeatDays),
            assigneeId: Value(d.assigneeId),
            assigneeName: Value(d.assigneeName),
            notes: Value(d.notes),
            syncState: Value(SyncState.pending.code),
            localUpdatedAt: Value(DateTime.now()),
          ));
      final pending = await _pendingOp(t.id, const [OutboxOps.create, OutboxOps.update]);
      if (pending != null) {
        final p = jsonDecode(pending.payload) as Map<String, dynamic>;
        p['body'] = {...(p['body'] as Map<String, dynamic>), ...d.toJson()};
        await (_db.update(_db.syncOutbox)..where((o) => o.seq.equals(pending.seq)))
            .write(db.SyncOutboxCompanion(payload: Value(jsonEncode(p))));
        return;
      }
      await _db.enqueue(
        farmId: t.farmId,
        entityType: 'task',
        entityId: t.id,
        operation: OutboxOps.update,
        method: 'PUT',
        path: '/farms/${t.farmId}/tasks/${t.id}',
        body: d.toJson(),
        baseVersion: t.serverVersion,
      );
    });
  }

  /// Đánh dấu xong (kèm hoạt động vừa ghi nhận nếu có). Việc lặp lại kế tiếp do server tạo, về máy khi đồng bộ.
  Future<void> complete(FarmTask t, {String? activityId}) => _transition(t, 'complete', 'DONE',
      body: {'activity_id': ?activityId}, extra: db.TasksCompanion(doneAt: Value(DateTime.now()), activityId: Value(activityId)));

  Future<void> cancel(FarmTask t) => _transition(t, 'cancel', 'CANCELLED');

  /// Hoàn tác "Xong" khi lệnh chưa gửi lên server: xóa lệnh trong hàng đợi và mở lại việc.
  /// Trả về false nếu lệnh đã gửi (lúc đó việc đã xong trên server, không hoàn tác được).
  Future<bool> undoComplete(FarmTask t) async {
    final op = await _pendingOp(t.id, const ['ACTION']);
    if (op == null || !('${jsonDecode(op.payload)['path']}').endsWith('/complete')) return false;
    await _db.transaction(() async {
      await (_db.delete(_db.syncOutbox)..where((o) => o.seq.equals(op.seq))).go();
      await (_db.update(_db.tasks)..where((r) => r.id.equals(t.id))).write(db.TasksCompanion(
            status: const Value('OPEN'),
            doneAt: const Value(null),
            activityId: const Value(null),
            syncState: Value(t.syncState.code),
            localUpdatedAt: Value(DateTime.now()),
          ));
    });
    return true;
  }

  Future<void> _transition(FarmTask t, String action, String status,
      {Map<String, dynamic> body = const {}, db.TasksCompanion extra = const db.TasksCompanion()}) async {
    await _db.transaction(() async {
      await (_db.update(_db.tasks)..where((r) => r.id.equals(t.id))).write(extra.copyWith(
            status: Value(status),
            syncState: Value(SyncState.pending.code),
            localUpdatedAt: Value(DateTime.now()),
          ));
      await _db.enqueue(
        farmId: t.farmId,
        entityType: 'task',
        entityId: t.id,
        operation: 'ACTION',
        path: '/farms/${t.farmId}/tasks/${t.id}/$action',
        body: body,
      );
    });
  }

  Future<db.SyncOutboxData?> _pendingOp(String id, List<String> ops) => (_db.select(_db.syncOutbox)
        ..where((o) =>
            o.entityType.equals('task') &
            o.entityId.equals(id) &
            o.state.equals(SyncState.pending.code) &
            o.operation.isIn(ops))
        ..orderBy([(o) => OrderingTerm.desc(o.seq)])
        ..limit(1))
      .getSingleOrNull();

  /// Bản từ server (đồng bộ). Bản trên máy còn thay đổi chưa đẩy được giữ nguyên.
  Future<void> saveServerTask(Map<String, dynamic> j) async {
    final local = await (_db.select(_db.tasks)..where((t) => t.id.equals(j['id'] as String))).getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    await _db.into(_db.tasks).insertOnConflictUpdate(db.TasksCompanion.insert(
          id: j['id'] as String,
          farmId: j['farm_id'] as String,
          title: j['title'] as String,
          dueOn: j['due_on'] as String,
          dueTime: Value(j['due_time'] as String?),
          orchardId: Value(j['orchard_id'] as String?),
          orchardName: Value(j['orchard_name'] as String?),
          activityTypeCode: Value(j['activity_type_code'] as String?),
          activityTypeName: Value(j['activity_type_name'] as String?),
          repeatDays: Value((j['repeat_days'] as num?)?.toInt()),
          assigneeId: Value(j['assignee_id'] as String?),
          assigneeName: Value(j['assignee_name'] as String?),
          notes: Value(j['notes'] as String?),
          status: Value(j['status'] as String),
          doneAt: Value(j['done_at'] == null ? null : DateTime.parse(j['done_at'] as String).toLocal()),
          doneByName: Value(j['done_by_name'] as String?),
          activityId: Value(j['activity_id'] as String?),
          serverVersion: Value((j['version'] as num).toInt()),
          syncState: Value(SyncState.synced.code),
        ));
  }

  FarmTask _toTask(db.TaskRow r) => FarmTask(
        id: r.id,
        farmId: r.farmId,
        title: r.title,
        dueOn: r.dueOn,
        dueTime: r.dueTime,
        status: r.status,
        syncState: SyncState.fromCode(r.syncState),
        orchardId: r.orchardId,
        orchardName: r.orchardName,
        activityTypeCode: r.activityTypeCode,
        activityTypeName: r.activityTypeName,
        repeatDays: r.repeatDays,
        assigneeId: r.assigneeId,
        assigneeName: r.assigneeName,
        notes: r.notes,
        doneAt: r.doneAt,
        doneByName: r.doneByName,
        activityId: r.activityId,
        serverVersion: r.serverVersion,
      );
}
