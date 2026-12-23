import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../domain/crop_cycle.dart';

/// Mùa vụ và chuyển giai đoạn (WF-06). Ghi trên máy trước, đồng bộ sau.
class CropCycleRepository {
  CropCycleRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  Stream<List<CropCycleInfo>> watchForOrchard(String orchardId) {
    final q = _db.select(_db.cropCycles)
      ..where((t) => t.orchardId.equals(orchardId))
      ..orderBy([(t) => OrderingTerm.desc(t.startDate)]);
    return q.watch().map((rows) => rows.map(_toInfo).toList());
  }

  /// Mùa vụ đang mở của mọi vườn trong trang trại, theo orchardId.
  Stream<Map<String, CropCycleInfo>> watchOpenByOrchard(String farmId) {
    final q = _db.select(_db.cropCycles)..where((t) => t.farmId.equals(farmId) & t.status.equals('OPEN'));
    return q.watch().map((rows) => {for (final r in rows) r.orchardId: _toInfo(r)});
  }

  Future<String> createCycle({
    required String farmId,
    required String orchardId,
    required String name,
    required String startDate,
    String? initialStageId,
    String? initialStageName,
    String? initialStageCode,
  }) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await _db
          .into(_db.cropCycles)
          .insert(
            db.CropCyclesCompanion.insert(
              id: id,
              farmId: farmId,
              orchardId: orchardId,
              name: name,
              startDate: startDate,
              currentStageCode: Value(initialStageCode),
              currentStageName: Value(initialStageName),
              syncState: Value(SyncState.pending.code),
            ),
          );
      // Vườn có mùa vụ mở thì không còn "Chuẩn bị".
      await (_db.update(
        _db.orchards,
      )..where((t) => t.id.equals(orchardId))).write(const db.OrchardsCompanion(displayStatus: Value('ACTIVE')));
      await _db.enqueue(
        farmId: farmId,
        entityType: 'crop_cycle',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/orchards/$orchardId/crop-cycles',
        body: {'id': id, 'name': name, 'start_date': startDate, 'initial_stage_template_id': ?initialStageId},
      );
    });
    return id;
  }

  Future<void> addStage({
    required String farmId,
    required String cycleId,
    required String templateId,
    required String templateName,
    required String templateCode,
    required String startedOn,
    String? expectedEndDate,
  }) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await (_db.update(_db.cropCycles)..where((t) => t.id.equals(cycleId))).write(
        db.CropCyclesCompanion(
          currentStageCode: Value(templateCode),
          currentStageName: Value(templateName),
          currentStageExpectedEnd: Value(expectedEndDate),
        ),
      );
      await _db.enqueue(
        farmId: farmId,
        entityType: 'growth_stage',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/crop-cycles/$cycleId/stages',
        body: {'id': id, 'template_id': templateId, 'started_on': startedOn, 'expected_end_date': expectedEndDate},
      );
    });
  }

  /// Chốt mùa vụ: khóa sổ của vụ và đưa vườn về "Chuẩn bị" để tạo được vụ mới.
  Future<void> closeCycle({required String farmId, required CropCycleInfo cycle, required String endDate}) =>
      _db.transaction(() async {
        await (_db.update(_db.cropCycles)..where((t) => t.id.equals(cycle.id))).write(
          db.CropCyclesCompanion(
            status: const Value('CLOSED'),
            endDate: Value(endDate),
            syncState: Value(SyncState.pending.code),
            localUpdatedAt: Value(DateTime.now()),
          ),
        );
        await (_db.update(_db.orchards)..where((t) => t.id.equals(cycle.orchardId) & t.status.equals('ACTIVE'))).write(
          const db.OrchardsCompanion(displayStatus: Value('PREPARING')),
        );
        await _db.enqueue(
          farmId: farmId,
          entityType: 'crop_cycle',
          entityId: cycle.id,
          operation: OutboxOps.action,
          path: '/farms/$farmId/crop-cycles/${cycle.id}/close',
          body: {'end_date': endDate},
        );
      });

  /// Số bản nháp của vườn có ngày nằm trong vụ (từ [from] đến [to]). Chốt vụ xong thì không xác nhận được nữa.
  Future<int> draftsInSeason(String orchardId, String from, String to) async {
    final acts =
        await (_db.select(_db.activities)..where(
              (t) =>
                  t.orchardIds.like('%"$orchardId"%') &
                  t.status.equals('DRAFT') &
                  t.performedOn.isBetweenValues(from, to),
            ))
            .get();
    final records =
        await (_db.select(_db.ledgerRecords)..where(
              (t) => t.orchardId.equals(orchardId) & t.status.equals('DRAFT') & t.occurredOn.isBetweenValues(from, to),
            ))
            .get();
    return acts.length + records.length;
  }

  /// Mùa vụ đã chốt chứa ngày [date] của một trong các vườn; null = ghi được. Cùng quy tắc với server
  /// (dbutil.CycleAt), kiểm tra ngay trên máy để người dùng không phải chờ tới lúc đồng bộ mới biết bị từ chối.
  Future<CropCycleInfo?> closedCycleAt(Iterable<String> orchardIds, String date) async {
    for (final id in orchardIds) {
      final cycles =
          await (_db.select(_db.cropCycles)..where(
                (t) =>
                    t.orchardId.equals(id) &
                    t.startDate.isSmallerOrEqualValue(date) &
                    (t.endDate.isNull() | t.endDate.isBiggerOrEqualValue(date)),
              ))
              .get();
      if (cycles.isEmpty || cycles.any((c) => c.status == 'OPEN')) continue;
      return _toInfo(cycles.first);
    }
    return null;
  }

  Future<void> pull(String farmId, List<String> orchardIds) async {
    for (final oid in orchardIds) {
      final res = await _api.get('/farms/$farmId/orchards/$oid/crop-cycles');
      final items = (res['items'] as List? ?? []).cast<Map<String, dynamic>>();
      await _db.transaction(() async {
        for (final c in items) {
          await saveServerCycle(c);
        }
      });
    }
  }

  Future<void> saveServerCycle(Map<String, dynamic> c) async {
    final local = await (_db.select(_db.cropCycles)..where((t) => t.id.equals(c['id'] as String))).getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    final st = c['current_stage'] as Map<String, dynamic>?;
    await _db
        .into(_db.cropCycles)
        .insertOnConflictUpdate(
          db.CropCyclesCompanion.insert(
            id: c['id'] as String,
            farmId: c['farm_id'] as String,
            orchardId: c['orchard_id'] as String,
            name: c['name'] as String,
            startDate: c['start_date'] as String,
            endDate: Value(c['end_date'] as String?),
            status: Value(c['status'] as String),
            currentStageCode: Value(st?['code'] as String?),
            currentStageName: Value(st?['name'] as String?),
            currentStageExpectedEnd: Value(st?['expected_end_date'] as String?),
            serverVersion: Value((c['version'] as num?)?.toInt()),
            syncState: Value(SyncState.synced.code),
          ),
        );
  }

  CropCycleInfo _toInfo(db.CropCycle r) => CropCycleInfo(
    id: r.id,
    orchardId: r.orchardId,
    name: r.name,
    startDate: r.startDate,
    status: r.status,
    endDate: r.endDate,
    currentStageCode: r.currentStageCode,
    currentStageName: r.currentStageName,
    currentStageExpectedEnd: r.currentStageExpectedEnd,
    pendingSync: r.syncState != SyncState.synced.code,
  );
}
