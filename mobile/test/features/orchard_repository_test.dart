import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late OrchardRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    final api = ApiClient(storage: TokenStorage(), onSessionExpired: () {});
    repo = OrchardRepository(api, db);
  });

  tearDown(() => db.close());

  test('tạo vườn offline: lưu trên máy và đưa vào hàng đợi đồng bộ', () async {
    final id = await repo.createOrchard(
        'farm-1', const OrchardDraft(name: 'Vườn A', areaHa: '2.5'));

    final orchards = await repo.watchOrchards('farm-1').first;
    expect(orchards, hasLength(1));
    expect(orchards.single.id, id);
    expect(orchards.single.syncState, SyncState.pending);
    // Chưa có mùa vụ → "Chuẩn bị".
    expect(orchards.single.displayStatus, OrchardDisplayStatus.preparing);

    final ops = await db.select(db.syncOutbox).get();
    expect(ops, hasLength(1));
    final payload = jsonDecode(ops.single.payload) as Map<String, dynamic>;
    expect(payload['path'], '/farms/farm-1/orchards');
    expect(payload['body']['id'], id);
    expect(payload['body']['area_ha'], '2.5');
  });

  test('thêm khu vực cộng tạm số cây vào vườn', () async {
    final id = await repo.createOrchard('farm-1', const OrchardDraft(name: 'Vườn A'));
    await repo.createBlock('farm-1', id,
        const BlockDraft(name: 'Khu 1', treeCount: 200, bearingCount: 180));
    await repo.createBlock('farm-1', id, const BlockDraft(name: 'Khu 2', treeCount: 120));

    final o = await repo.watchOrchard(id).first;
    expect(o!.blockCount, 2);
    expect(o.treeCount, 320);
    expect(o.bearingCount, 180);
    expect(await repo.watchBlocks(id).first, hasLength(2));
  });

  test('dữ liệu server không ghi đè bản ghi đang chờ đồng bộ', () async {
    final id = await repo.createOrchard('farm-1', const OrchardDraft(name: 'Tên trên máy'));
    await repo.saveServerOrchard({
      'id': id,
      'farm_id': 'farm-1',
      'name': 'Tên trên server',
      'status': 'ACTIVE',
      'display_status': 'ACTIVE',
      'block_count': 0,
      'tree_count': 0,
      'bearing_count': 0,
      'version': 5,
    });
    final o = await repo.watchOrchard(id).first;
    expect(o!.name, 'Tên trên máy');
  });
}
