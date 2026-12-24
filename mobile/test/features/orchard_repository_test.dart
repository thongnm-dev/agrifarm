import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart' hide Orchard;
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

  Future<List<Map<String, dynamic>>> outbox() async => [
    for (final o in await db.select(db.syncOutbox).get())
      {'type': o.entityType, ...jsonDecode(o.payload) as Map<String, dynamic>},
  ];
  group('tạm ngưng, lưu trữ, mở lại', () {
    Future<Orchard> only(String id) async => (await repo.watchOrchard(id).first)!;

    test('lưu trữ đưa vườn khỏi danh sách, mở lại đưa về; chỉ gửi trạng thái cuối', () async {
      final id = await repo.createOrchard('farm-1', const OrchardDraft(name: 'Vườn A', areaHa: '2'));
      await repo.setStatus(await only(id), 'ARCHIVED');
      expect(await repo.watchOrchards('farm-1').first, isEmpty);
      final archived = (await repo.watchOrchards('farm-1', archived: true).first).single;
      expect(archived.displayStatus, OrchardDisplayStatus.archived);
      // Vườn chưa gửi lên server: gộp vào thao tác tạo, server nhận luôn trạng thái.
      var ops = await outbox();
      expect(ops, hasLength(1));
      expect(ops.single['body']['status'], 'ARCHIVED');
      expect(ops.single['body']['id'], id);

      await repo.setStatus(archived, 'ACTIVE');
      expect((await repo.watchOrchards('farm-1').first).single.displayStatus, OrchardDisplayStatus.preparing);
      ops = await outbox();
      expect(ops.single['body'], isNot(contains('status')));
    });

    test('vườn đã có trên server gửi PUT kèm đủ thông tin; sửa tên sau đó giữ trạng thái', () async {
      await repo.saveServerOrchard({
        'id': 'o1', 'farm_id': 'farm-1', 'name': 'Vườn A', 'status': 'ACTIVE', 'display_status': 'ACTIVE',
        'area_ha': '1.5', 'block_count': 1, 'tree_count': 10, 'bearing_count': 5, 'version': 7,
      });
      await repo.setStatus(await only('o1'), 'PAUSED');
      final paused = await only('o1');
      expect(paused.displayStatus, OrchardDisplayStatus.paused);
      expect(paused.treeCount, 10);
      await repo.updateOrchard(paused, const OrchardDraft(name: 'Vườn B', areaHa: '1.5'));
      final op = (await outbox()).single;
      expect(op['method'], 'PUT');
      expect(op['body'], containsPair('status', 'PAUSED'));
      expect(op['body'], containsPair('name', 'Vườn B'));
      expect(op['body'], containsPair('area_ha', '1.5'));
    });

    test('mở lại vườn đang có mùa vụ thì về "Đang hoạt động"', () async {
      final id = await repo.createOrchard('farm-1', const OrchardDraft(name: 'Vườn A'));
      await db.into(db.cropCycles).insert(CropCyclesCompanion.insert(
          id: 'c1', farmId: 'farm-1', orchardId: id, name: 'Vụ 2026', startDate: '2026-01-01'));
      await repo.setStatus(await only(id), 'PAUSED');
      await repo.setStatus(await only(id), 'ACTIVE');
      expect((await only(id)).displayStatus, OrchardDisplayStatus.active);
    });
  });

  Future<void> seedServer({List<String> blocks = const ['b1'], int? blockCount}) async {
    await repo.saveServerOrchard({
      'id': 'o1', 'farm_id': 'farm-1', 'name': 'Vườn A', 'status': 'ACTIVE', 'area_ha': '2.0000', //
      'block_count': blockCount ?? blocks.length, 'tree_count': 100 * blocks.length, 'bearing_count': 0, 'version': 3,
    });
    for (final b in blocks) {
      await repo.saveServerBlock({
        'id': b, 'farm_id': 'farm-1', 'orchard_id': 'o1', 'name': 'Lô $b', 'variety_name': 'Ri6', 'area_ha': '2.0000', //
        'planted_year': 2019, 'tree_count': 100, 'bearing_count': 0, 'version': 5,
      });
    }
  }

  group('form vườn gồm số cây', () {
    test('thêm vườn: một khu ngầm giữ giống và số cây, sửa lại không sinh khu thứ hai', () async {
      const d = OrchardDraft(name: 'Vườn A', areaHa: '2');
      final id = await repo.saveOrchard('farm-1', d, trees: const TreeInfo(varietyName: 'Ri6', treeCount: 100, bearingCount: 80));
      var o = (await repo.watchOrchard(id).first)!;
      expect((o.treeCount, o.bearingCount, o.blockCount), (100, 80, 1));
      await repo.saveOrchard('farm-1', d, current: o, trees: const TreeInfo(varietyName: 'Dona', treeCount: 95, bearingCount: 80));
      o = (await repo.watchOrchard(id).first)!;
      expect((o.treeCount, o.blockCount), (95, 1));
      final ops = await outbox();
      expect(ops.map((e) => e['type']), ['orchard', 'orchard_block']);
      expect(ops.last['body'], allOf(containsPair('tree_count', 95), containsPair('variety_name', 'Dona'), containsPair('area_ha', '2')));
    });

    test('không nhập gì về cây thì không tạo khu', () async {
      await repo.saveOrchard('farm-1', const OrchardDraft(name: 'Vườn A'), trees: const TreeInfo());
      expect((await outbox()).map((e) => e['type']), ['orchard']);
    });

    test('hai máy cùng nhập số cây lần đầu cho một vườn: cùng một id khu', () async {
      Future<String> onNewPhone() async {
        final d = AppDatabase(NativeDatabase.memory());
        repo = OrchardRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), d);
        await seedServer(blocks: []);
        final o = (await repo.watchOrchard('o1').first)!;
        await repo.saveOrchard('farm-1', OrchardDraft.fromOrchard(o), current: o, trees: const TreeInfo(treeCount: 10));
        final id = (await repo.watchBlocks('o1').first).single.id;
        await d.close();
        return id;
      }

      expect(await onNewPhone(), await onNewPhone());
    });

    test('chỉ đổi số cây: gửi đúng một mốc số cây, không sửa vườn', () async {
      await seedServer();
      final o = (await repo.watchOrchard('o1').first)!;
      await repo.saveOrchard('farm-1', const OrchardDraft(name: 'Vườn A', areaHa: '2'),
          current: o, trees: const TreeInfo(varietyName: 'Ri6', plantedYear: 2019, treeCount: 97));
      final op = (await outbox()).single;
      expect(op['path'], '/farms/farm-1/orchards/o1/blocks/b1/tree-counts');
      expect(op['body'], containsPair('tree_count', 97));
    });

    test('vườn cũ có hai khu, hoặc khu chưa tải về: không đụng số cây', () async {
      await seedServer(blocks: ['b1', 'b2']);
      final o = (await repo.watchOrchard('o1').first)!;
      await repo.saveOrchard('farm-1', OrchardDraft.fromOrchard(o), current: o, trees: const TreeInfo(treeCount: 1));
      expect(await outbox(), isEmpty);
      await db.delete(db.orchardBlocks).go();
      await repo.saveOrchard('farm-1', OrchardDraft.fromOrchard(o), current: o, trees: const TreeInfo(treeCount: 1));
      expect(await outbox(), isEmpty);
    });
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

  test('sửa vườn đã đồng bộ: PUT kèm base_version, sửa tiếp thì gộp vào cùng thao tác', () async {
    await repo.saveServerOrchard({
      'id': 'o1',
      'farm_id': 'farm-1',
      'name': 'Vườn A',
      'latitude': '12.680000',
      'longitude': '108.040000',
      'status': 'ACTIVE',
      'display_status': 'ACTIVE',
      'block_count': 0,
      'tree_count': 0,
      'bearing_count': 0,
      'version': 7,
    });
    var o = (await repo.watchOrchard('o1').first)!;
    expect(o.hasLocation, isTrue);
    expect(o.latitude, '12.680000');

    await repo.updateOrchard(o, OrchardDraft.fromOrchard(o));
    o = (await repo.watchOrchard('o1').first)!;
    final d = OrchardDraft.fromOrchard(o);
    await repo.updateOrchard(
        o,
        OrchardDraft(name: 'Vườn A1', latitude: '12.700000', longitude: '108.050000', address: d.address));

    final ops = await db.select(db.syncOutbox).get();
    expect(ops, hasLength(1));
    final p = jsonDecode(ops.single.payload) as Map<String, dynamic>;
    expect(p['method'], 'PUT');
    expect(p['path'], '/farms/farm-1/orchards/o1');
    expect(p['base_version'], 7);
    expect(p['body']['name'], 'Vườn A1');
    expect(p['body']['latitude'], '12.700000');
    expect(p['body']['status'], 'ACTIVE');
    o = (await repo.watchOrchard('o1').first)!;
    expect(o.syncState, SyncState.pending);
    expect(o.longitude, '108.050000');
  });

  test('sửa vườn mới tạo offline: gộp vào thao tác tạo', () async {
    final id = await repo.createOrchard('farm-1', const OrchardDraft(name: 'Vườn B'));
    final o = (await repo.watchOrchard(id).first)!;
    await repo.updateOrchard(o, const OrchardDraft(name: 'Vườn B', latitude: '11.000000', longitude: '107.000000'));
    final ops = await db.select(db.syncOutbox).get();
    expect(ops, hasLength(1));
    final p = jsonDecode(ops.single.payload) as Map<String, dynamic>;
    expect(p['method'], isNot('PUT'));
    expect(p['body']['id'], id);
    expect(p['body']['latitude'], '11.000000');
    expect((p['body'] as Map).containsKey('status'), isFalse);
  });

  test('đọc tọa độ dán từ Google Maps', () {
    expect(parseLatLon('12.681234, 108.041111'), (lat: '12.681234', lon: '108.041111'));
    expect(parseLatLon(' 12.5 108 '), (lat: '12.500000', lon: '108.000000'));
    expect(parseLatLon('12.5'), isNull);
    expect(parseLatLon('95, 108'), isNull);
    expect(parseLatLon('abc, 1'), isNull);
  });
}
