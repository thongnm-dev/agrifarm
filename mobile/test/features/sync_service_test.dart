import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/outbox.dart';
import 'package:agrifarm/core/sync/sync_service.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/catalog/data/catalog_repository.dart';
import 'package:agrifarm/features/crop_cycle/data/crop_cycle_repository.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Server giả: ghi lại request /sync/push và trả kết quả soạn sẵn.
class FakeApi extends ApiClient {
  FakeApi() : super(storage: TokenStorage(), onSessionExpired: () {});

  final pushed = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> Function(List ops) onPush = (_) => [];
  List<Map<String, dynamic>> pullPages = [];

  @override
  Future<Map<String, dynamic>> post(String path, {Object? body, bool auth = true, String? idempotencyKey}) async {
    final b = body as Map<String, dynamic>;
    pushed.add(b);
    return {'results': onPush(b['ops'] as List)};
  }

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    if (pullPages.isEmpty) return {'changes': [], 'next_cursor': int.parse(query!['cursor'] as String), 'has_more': false};
    return pullPages.removeAt(0);
  }
}

Map<String, dynamic> orchardRow(String id, {int version = 10, String name = 'Vườn A'}) => {
  'id': id,
  'farm_id': 'farm-1',
  'name': name,
  'status': 'ACTIVE',
  'block_count': 0,
  'tree_count': 0,
  'bearing_count': 0,
  'version': version,
};

void main() {
  late AppDatabase db;
  late FakeApi api;
  late OrchardRepository orchards;
  late SyncService sync;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = FakeApi();
    orchards = OrchardRepository(api, db);
    sync = SyncService(
      api,
      db,
      orchards,
      CatalogRepository(api, db),
      CropCycleRepository(api, db),
      ActivityRepository(api, db),
      FinanceRepository(api, db),
    );
  });

  tearDown(() => db.close());

  test('đẩy thao tác qua /sync/push với đường dẫn tương đối và op_id', () async {
    final id = await orchards.createOrchard('farm-1', const OrchardDraft(name: 'Vườn A'));
    api.onPush = (ops) => [
      {'op_id': (ops.single as Map)['op_id'], 'status': 'applied', 'row': orchardRow(id)},
    ];

    final r = await sync.run('farm-1');

    expect(r.pushed, 1);
    final req = api.pushed.single;
    expect(req['schema_version'], db.schemaVersion);
    final op = (req['ops'] as List).single as Map;
    expect(op['method'], 'POST');
    expect(op['path'], '/orchards');
    final outbox = await db.select(db.syncOutbox).get();
    expect(outbox.single.state, 'DONE');
    final o = await db.select(db.orchards).getSingle();
    expect(o.syncState, SyncState.synced.code);
    expect(o.serverVersion, 10);
  });

  test('xung đột giữ bản server; "Giữ bản trên máy chủ" áp dụng bản đó', () async {
    final id = await orchards.createOrchard('farm-1', const OrchardDraft(name: 'Vườn máy'));
    api.onPush = (ops) => [
      {
        'op_id': (ops.single as Map)['op_id'],
        'status': 'conflict',
        'error': {'code': 'VERSION_CONFLICT', 'message': 'Dữ liệu đã bị thay đổi'},
        'row': orchardRow(id, name: 'Vườn server', version: 12),
      },
    ];
    await sync.run('farm-1');

    var op = await db.select(db.syncOutbox).getSingle();
    expect(op.state, SyncState.conflict.code);
    expect(op.lastError, 'Dữ liệu đã bị thay đổi');
    expect((await db.select(db.orchards).getSingle()).syncState, SyncState.conflict.code);

    await sync.discard(op.seq);
    op = await db.select(db.syncOutbox).getSingle();
    expect(op.state, 'DONE');
    final o = await db.select(db.orchards).getSingle();
    expect(o.name, 'Vườn server');
    expect(o.syncState, SyncState.synced.code);
  });

  test('bản tạo bị từ chối và bỏ đi thì xóa khỏi máy; thử lại đưa về hàng đợi', () async {
    await orchards.createOrchard('farm-1', const OrchardDraft(name: 'Vườn lỗi'));
    api.onPush = (ops) => [
      {'op_id': (ops.single as Map)['op_id'], 'status': 'rejected', 'error': {'code': 'VALIDATION'}},
    ];
    await sync.run('farm-1');
    var op = await db.select(db.syncOutbox).getSingle();
    expect(op.state, SyncState.failed.code);
    expect(op.lastError, 'Máy chủ từ chối thao tác');

    await sync.retry(op.seq);
    op = await db.select(db.syncOutbox).getSingle();
    expect(op.state, SyncState.pending.code);

    await (db.update(db.syncOutbox)).write(const SyncOutboxCompanion(state: Value('FAILED')));
    await sync.discard(op.seq);
    expect(await db.select(db.orchards).get(), isEmpty);
  });

  test('bỏ lệnh chốt vụ bị từ chối: lần đồng bộ sau kéo lại từ đầu để lấy đúng bản server', () async {
    await db.into(db.cropCycles).insert(CropCyclesCompanion.insert(
        id: 'c1', farmId: 'farm-1', orchardId: 'o1', name: 'Vụ 1', startDate: '2026-01-01', syncState: const Value('SYNCED')));
    await db.into(db.cachedResponses).insert(
        CachedResponsesCompanion.insert(key: SyncService.cursorKey('farm-1'), body: '99', fetchedAt: DateTime.now()));
    final cycles = CropCycleRepository(api, db);
    await cycles.closeCycle(farmId: 'farm-1', cycle: (await cycles.watchForOrchard('o1').first).single, endDate: '2026-06-01');
    api.onPush = (ops) => [
      {'op_id': (ops.single as Map)['op_id'], 'status': 'rejected', 'error': {'code': 'FORBIDDEN'}},
    ];
    await sync.run('farm-1');
    final op = await db.select(db.syncOutbox).getSingle();
    await sync.discard(op.seq);
    expect(await sync.readCursor('farm-1'), 0);
    expect((await db.select(db.cropCycles).getSingle()).syncState, SyncState.synced.code);
  });

  test('pull áp dụng thay đổi, xóa bản đã bị xóa trên server và lưu con trỏ', () async {
    api.pullPages = [
      {
        'changes': [
          {'type': 'orchard', 'id': 'o-1', 'version': 5, 'deleted': false, 'data': orchardRow('o-1', version: 5)},
          {'type': 'orchard', 'id': 'o-2', 'version': 6, 'deleted': false, 'data': orchardRow('o-2', version: 6)},
        ],
        'next_cursor': 6,
        'has_more': true,
      },
      {
        'changes': [
          {'type': 'orchard', 'id': 'o-1', 'version': 7, 'deleted': true},
        ],
        'next_cursor': 7,
        'has_more': false,
      },
    ];

    await sync.run('farm-1');

    final rows = await db.select(db.orchards).get();
    expect(rows.map((o) => o.id), ['o-2']);
    expect(await sync.readCursor('farm-1'), 7);
  });

  test('thông báo lỗi lấy từ phần error', () {
    expect(SyncService.errorMessage({'code': 'X', 'message': 'Sai'}), 'Sai');
    expect(SyncService.errorMessage({'error': {'message': 'Lồng'}}), 'Lồng');
    expect(SyncService.errorMessage(null), 'Máy chủ từ chối thao tác');
  });

  test('outbox lưu method và base_version cho cập nhật có điều kiện', () async {
    await db.enqueue(
      farmId: 'farm-1',
      entityType: 'orchard',
      entityId: 'o-1',
      operation: 'UPDATE',
      method: 'PUT',
      path: '/farms/farm-1/orchards/o-1',
      body: {'name': 'Mới'},
      baseVersion: 4,
    );
    final p = jsonDecode((await db.select(db.syncOutbox).getSingle()).payload) as Map;
    expect(p['method'], 'PUT');
    expect(p['base_version'], 4);
  });
}
