import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../domain/orchard.dart';

/// Repository offline-first: ghi vào Drift trước, đưa thao tác vào hàng đợi,
/// rồi đồng bộ khi có mạng (ADR-004, ADR-016).
class OrchardRepository {
  OrchardRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  /// [archived]: chỉ vườn đã lưu trữ; mặc định là các vườn còn lại.
  Stream<List<Orchard>> watchOrchards(String farmId, {bool archived = false}) {
    final q = _db.select(_db.orchards)
      ..where((t) =>
          t.farmId.equals(farmId) & (archived ? t.status.equals('ARCHIVED') : t.status.isNotValue('ARCHIVED')))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch().map((rows) => rows.map(_toOrchard).toList());
  }

  Stream<Orchard?> watchOrchard(String id) =>
      (_db.select(_db.orchards)..where((t) => t.id.equals(id)))
          .watchSingleOrNull()
          .map((r) => r == null ? null : _toOrchard(r));

  Stream<List<OrchardBlock>> watchBlocks(String orchardId) {
    final q = _db.select(_db.orchardBlocks)
      ..where((t) => t.orchardId.equals(orchardId))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch().map((rows) => rows.map(_toBlock).toList());
  }

  OrchardBlock _toBlock(db.OrchardBlock r) => OrchardBlock(
        id: r.id,
        orchardId: r.orchardId,
        name: r.name,
        syncState: SyncState.fromCode(r.syncState),
        varietyName: r.varietyName,
        areaHa: r.areaHa,
        plantedYear: r.plantedYear,
        treeCount: r.treeCount,
        bearingCount: r.bearingCount,
        serverVersion: r.serverVersion,
      );

  /// Lưu form vườn gồm cả giống và số cây. Trên server số cây nằm ở khu vực (để giữ lịch sử số cây),
  /// nên mỗi vườn có một khu ngầm "Cả vườn" mà người dùng không thấy.
  /// Vườn cũ đang có từ hai khu trở lên thì không đụng tới các khu đó.
  Future<String> saveOrchard(String farmId, OrchardDraft d,
      {Orchard? current, TreeInfo? trees}) {
    return _db.transaction(() async {
      final String id;
      if (current == null) {
        id = await createOrchard(farmId, d);
      } else {
        id = current.id;
        if (!_sameOrchard(current, d)) await updateOrchard(current, d);
      }
      if (trees == null) return id;
      final blocks = await (_db.select(_db.orchardBlocks)..where((t) => t.orchardId.equals(id))).get();
      if (blocks.length > 1) return id;
      if (blocks.isEmpty) {
        // Server đã có khu nhưng máy chưa tải về: tạo thêm sẽ thành hai khu, cộng đôi số cây.
        if (trees.isEmpty || (current?.blockCount ?? 0) > 0) return id;
        await createBlock(
          farmId,
          id,
          BlockDraft(
            name: 'Cả vườn',
            varietyName: trees.varietyName,
            areaHa: d.areaHa,
            plantedYear: trees.plantedYear,
            treeCount: trees.treeCount,
            bearingCount: trees.bearingCount,
          ),
          // Id tính từ id vườn: hai máy cùng nhập khi mất mạng vẫn chỉ ra một khu.
          id: const Uuid().v5(Namespace.oid.value, 'agrifarm:whole-orchard:$id'),
        );
        return id;
      }
      final b = _toBlock(blocks.single);
      await updateBlock(
        farmId,
        b,
        BlockDraft(
          name: b.name,
          varietyName: trees.varietyName,
          areaHa: d.areaHa == null || _sameNumber(d.areaHa, b.areaHa) ? b.areaHa : d.areaHa,
          plantedYear: trees.plantedYear,
          treeCount: trees.treeCount,
          bearingCount: trees.bearingCount,
        ),
      );
      return id;
    });
  }

  /// "1.0000" của server và "1" người dùng thấy là một.
  static bool _sameNumber(String? a, String? b) =>
      a == b || (a != null && b != null && num.tryParse(a) != null && num.tryParse(a) == num.tryParse(b));

  static bool _sameOrchard(Orchard o, OrchardDraft d) =>
      o.name == d.name &&
      o.code == d.code &&
      o.plantingAreaCode == d.plantingAreaCode &&
      o.plantedOn == d.plantedOn &&
      o.address == d.address &&
      o.notes == d.notes &&
      _sameNumber(o.areaHa, d.areaHa) &&
      _sameNumber(o.latitude, d.latitude) &&
      _sameNumber(o.longitude, d.longitude);

  /// Tạo vườn trên máy với UUID do client sinh; không cần mạng.
  Future<String> createOrchard(String farmId, OrchardDraft d) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      await _db.into(_db.orchards).insert(db.OrchardsCompanion.insert(
            id: id,
            farmId: farmId,
            name: d.name,
            code: Value(d.code),
            plantingAreaCode: Value(d.plantingAreaCode),
            areaHa: Value(d.areaHa),
            plantedOn: Value(d.plantedOn),
            address: Value(d.address),
            latitude: Value(d.latitude),
            longitude: Value(d.longitude),
            notes: Value(d.notes),
            syncState: Value(SyncState.pending.code),
          ));
      await _db.enqueue(
        farmId: farmId,
        entityType: 'orchard',
        entityId: id,
        operation: OutboxOps.create,
        path: '/farms/$farmId/orchards',
        body: {'id': id, ...d.toJson()},
      );
    });
    return id;
  }

  /// Sửa vườn trên máy rồi đưa thao tác PUT vào hàng đợi.
  /// Nếu vườn còn thao tác chưa đẩy (tạo hoặc sửa trước đó) thì gộp vào thao tác đó,
  /// để không gửi nhiều lần sửa với cùng base_version.
  Future<void> updateOrchard(Orchard o, OrchardDraft d) => _put(o, d, o.status);

  /// Tạm ngưng, lưu trữ hoặc mở lại vườn ([status]: ACTIVE, PAUSED, ARCHIVED). Chạy được khi mất mạng;
  /// nhật ký, thu chi của vườn giữ nguyên.
  Future<void> setStatus(Orchard o, String status) => _db.transaction(() async {
        await _put(o, OrchardDraft.fromOrchard(o), status);
        final open = status != 'ACTIVE'
            ? null
            : await (_db.select(_db.cropCycles)
                  ..where((t) => t.orchardId.equals(o.id) & t.status.isNotValue('CLOSED'))
                  ..limit(1))
                .getSingleOrNull();
        final display = status != 'ACTIVE' ? status : open == null ? 'PREPARING' : 'ACTIVE';
        await (_db.update(_db.orchards)..where((t) => t.id.equals(o.id)))
            .write(db.OrchardsCompanion(status: Value(status), displayStatus: Value(display)));
      });

  Future<void> _put(Orchard o, OrchardDraft d, String status) async {
    await _db.transaction(() async {
      await (_db.update(_db.orchards)..where((t) => t.id.equals(o.id))).write(db.OrchardsCompanion(
            name: Value(d.name),
            code: Value(d.code),
            plantingAreaCode: Value(d.plantingAreaCode),
            areaHa: Value(d.areaHa),
            plantedOn: Value(d.plantedOn),
            address: Value(d.address),
            latitude: Value(d.latitude),
            longitude: Value(d.longitude),
            notes: Value(d.notes),
            syncState: Value(SyncState.pending.code),
          ));
      final pending = await (_db.select(_db.syncOutbox)
            ..where((t) =>
                t.entityType.equals('orchard') &
                t.entityId.equals(o.id) &
                t.state.equals(SyncState.pending.code))
            ..orderBy([(t) => OrderingTerm.desc(t.seq)])
            ..limit(1))
          .getSingleOrNull();
      if (pending != null) {
        final p = jsonDecode(pending.payload) as Map<String, dynamic>;
        p['body'] = {...(p['body'] as Map<String, dynamic>), ...d.toJson(), 'status': status};
        // Vườn tạo mới mặc định đang hoạt động, server không cần nhận trạng thái.
        if (pending.operation == OutboxOps.create && status == 'ACTIVE') (p['body'] as Map<String, dynamic>).remove('status');
        await (_db.update(_db.syncOutbox)..where((t) => t.seq.equals(pending.seq)))
            .write(db.SyncOutboxCompanion(payload: Value(jsonEncode(p))));
        return;
      }
      await _db.enqueue(
        farmId: o.farmId,
        entityType: 'orchard',
        entityId: o.id,
        operation: OutboxOps.update,
        method: 'PUT',
        path: '/farms/${o.farmId}/orchards/${o.id}',
        body: {...d.toJson(), 'status': status},
        baseVersion: o.serverVersion,
      );
    });
  }

  Future<String> createBlock(
      String farmId, String orchardId, BlockDraft d, {String? id}) async {
    final blockId = id ?? const Uuid().v4();
    await _db.transaction(() async {
      await _db.into(_db.orchardBlocks).insert(db.OrchardBlocksCompanion.insert(
            id: blockId,
            farmId: farmId,
            orchardId: orchardId,
            name: d.name,
            varietyName: Value(d.varietyName),
            areaHa: Value(d.areaHa),
            plantedYear: Value(d.plantedYear),
            treeCount: Value(d.treeCount ?? 0),
            bearingCount: Value(d.bearingCount ?? 0),
            syncState: Value(SyncState.pending.code),
          ));
      // Cộng tạm số cây/khu vực vào vườn để màn hình đúng ngay khi offline.
      await _db.customUpdate(
        'UPDATE orchards SET block_count = block_count + 1, '
        'tree_count = tree_count + ?, bearing_count = bearing_count + ? WHERE id = ?',
        variables: [
          Variable.withInt(d.treeCount ?? 0),
          Variable.withInt(d.bearingCount ?? 0),
          Variable.withString(orchardId),
        ],
        updates: {_db.orchards},
      );
      await _db.enqueue(
        farmId: farmId,
        entityType: 'orchard_block',
        entityId: blockId,
        operation: OutboxOps.create,
        path: '/farms/$farmId/orchards/$orchardId/blocks',
        body: {'id': blockId, ...d.toJson()},
      );
    });
    return blockId;
  }

  /// Sửa khu vực. Số cây đổi thì ghi thành một mốc mới, không ghi đè lịch sử số cây trên server.
  Future<void> updateBlock(String farmId, OrchardBlock b, BlockDraft d) async {
    final trees = d.treeCount ?? 0, bearing = d.bearingCount ?? 0;
    final countsChanged = trees != b.treeCount || bearing != b.bearingCount;
    final infoChanged =
        d.name != b.name || d.varietyName != b.varietyName || d.areaHa != b.areaHa || d.plantedYear != b.plantedYear;
    if (!countsChanged && !infoChanged) return;
    await _db.transaction(() async {
      await (_db.update(_db.orchardBlocks)..where((t) => t.id.equals(b.id))).write(db.OrchardBlocksCompanion(
        name: Value(d.name),
        varietyName: Value(d.varietyName),
        areaHa: Value(d.areaHa),
        plantedYear: Value(d.plantedYear),
        treeCount: Value(trees),
        bearingCount: Value(bearing),
        syncState: infoChanged ? Value(SyncState.pending.code) : const Value.absent(),
        localUpdatedAt: Value(DateTime.now()),
      ));
      if (countsChanged) {
        await _db.customUpdate(
          'UPDATE orchards SET tree_count = tree_count + ?, bearing_count = bearing_count + ? WHERE id = ?',
          variables: [
            Variable.withInt(trees - b.treeCount),
            Variable.withInt(bearing - b.bearingCount),
            Variable.withString(b.orchardId),
          ],
          updates: {_db.orchards},
        );
      }
      final path = '/farms/$farmId/orchards/${b.orchardId}/blocks/${b.id}';
      final creating = await (_db.select(_db.syncOutbox)
            ..where((t) =>
                t.entityType.equals('orchard_block') &
                t.entityId.equals(b.id) &
                t.operation.equals(OutboxOps.create) &
                t.state.equals(SyncState.pending.code))
            ..limit(1))
          .get();
      if (infoChanged || creating.isNotEmpty) {
        await _db.enqueueEdit(
          farmId: farmId,
          entityType: 'orchard_block',
          entityId: b.id,
          path: path,
          // Khu vực chưa lên server: số cây ban đầu đi cùng thao tác tạo.
          body: creating.isNotEmpty ? d.toJson() : d.infoJson(),
          baseVersion: b.serverVersion,
        );
      }
      if (countsChanged && creating.isEmpty) {
        final id = const Uuid().v4();
        await _db.enqueue(
          farmId: farmId,
          entityType: 'tree_count',
          entityId: id,
          operation: OutboxOps.create,
          path: '$path/tree-counts',
          body: {
            'id': id,
            'effective_date': isoDate(DateTime.now()),
            'tree_count': trees,
            'bearing_count': bearing,
          },
        );
      }
    });
  }

  /// Kéo danh sách vườn và khu vực từ server. Bản ghi đang chờ đồng bộ trên máy được giữ nguyên.
  Future<void> pull(String farmId) async {
    final res = await _api.get('/farms/$farmId/orchards');
    final items = (res['items'] as List? ?? []).cast<Map<String, dynamic>>();
    final blocks = <Map<String, dynamic>>[];
    for (final o in items) {
      final b = await _api.get('/farms/$farmId/orchards/${o['id']}/blocks');
      blocks.addAll((b['items'] as List? ?? []).cast<Map<String, dynamic>>());
    }
    await _db.transaction(() async {
      for (final o in items) {
        await saveServerOrchard(o);
      }
      for (final b in blocks) {
        await saveServerBlock(b);
      }
    });
  }

  Future<void> saveServerOrchard(Map<String, dynamic> o) async {
    final local = await (_db.select(_db.orchards)
          ..where((t) => t.id.equals(o['id'] as String)))
        .getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    await _db.into(_db.orchards).insertOnConflictUpdate(db.OrchardsCompanion.insert(
          id: o['id'] as String,
          farmId: o['farm_id'] as String,
          name: o['name'] as String,
          code: Value(o['code'] as String?),
          plantingAreaCode: Value(o['planting_area_code'] as String?),
          areaHa: Value(o['area_ha'] as String?),
          plantedOn: Value(o['planted_on'] as String?),
          address: Value(o['address'] as String?),
          latitude: Value(_coord(o['latitude'])),
          longitude: Value(_coord(o['longitude'])),
          notes: Value(o['notes'] as String?),
          status: Value(o['status'] as String),
          displayStatus: Value(o['display_status'] as String?),
          blockCount: Value((o['block_count'] as num).toInt()),
          treeCount: Value((o['tree_count'] as num).toInt()),
          bearingCount: Value((o['bearing_count'] as num).toInt()),
          serverVersion: Value((o['version'] as num).toInt()),
          syncState: Value(SyncState.synced.code),
        ));
  }

  Future<void> saveServerBlock(Map<String, dynamic> b) async {
    final local = await (_db.select(_db.orchardBlocks)
          ..where((t) => t.id.equals(b['id'] as String)))
        .getSingleOrNull();
    if (local != null && local.syncState != SyncState.synced.code) return;
    await _db
        .into(_db.orchardBlocks)
        .insertOnConflictUpdate(db.OrchardBlocksCompanion.insert(
          id: b['id'] as String,
          farmId: b['farm_id'] as String,
          orchardId: b['orchard_id'] as String,
          name: b['name'] as String,
          varietyName: Value(b['variety_name'] as String?),
          areaHa: Value(b['area_ha'] as String?),
          plantedYear: Value((b['planted_year'] as num?)?.toInt()),
          treeCount: Value((b['tree_count'] as num).toInt()),
          bearingCount: Value((b['bearing_count'] as num).toInt()),
          serverVersion: Value((b['version'] as num).toInt()),
          syncState: Value(SyncState.synced.code),
        ));
  }

  /// Server trả NUMERIC dạng chuỗi ("12.681234"); giữ nguyên chuỗi.
  static String? _coord(Object? v) => v?.toString();

  Orchard _toOrchard(db.Orchard r) => Orchard(
        id: r.id,
        farmId: r.farmId,
        name: r.name,
        status: r.status,
        // Bản ghi mới tạo trên máy chưa có mùa vụ → "Chuẩn bị".
        displayStatus: OrchardDisplayStatus.fromCode(r.displayStatus),
        syncState: SyncState.fromCode(r.syncState),
        code: r.code,
        plantingAreaCode: r.plantingAreaCode,
        areaHa: r.areaHa,
        plantedOn: r.plantedOn,
        address: r.address,
        latitude: r.latitude,
        longitude: r.longitude,
        notes: r.notes,
        blockCount: r.blockCount,
        treeCount: r.treeCount,
        bearingCount: r.bearingCount,
        serverVersion: r.serverVersion,
      );
}
