import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/activity/domain/activity.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sửa bản nháp: bản chưa lên server thì thay body thao tác tạo, bản đã lên thì PUT kèm version.
void main() {
  late AppDatabase db;
  late ApiClient api;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = ApiClient(storage: TokenStorage(), onSessionExpired: () {});
  });
  tearDown(() => db.close());

  Future<List<(String, Map<String, dynamic>)>> outbox() async => [
        for (final o in await db.select(db.syncOutbox).get()) (o.operation, jsonDecode(o.payload) as Map<String, dynamic>),
      ];

  ActivityDraft draft(String date, {double qty = 2}) => ActivityDraft(
        activityTypeId: 't1',
        activityTypeCode: 'SPRAY',
        activityTypeName: 'Phun thuốc',
        performedOn: date,
        orchardIds: const ['o1'],
        orchardNames: const ['Vườn A'],
        products: [
          ActivityProductDraft(
            productId: 'p1',
            productName: 'Thuốc X',
            quantity: qty,
            unitId: 'u1',
            unitCode: 'l',
            baseQuantity: qty,
            baseUnitCode: 'l',
            avgCost: 100000,
            stockQty: 10,
          ),
        ],
      );

  test('sửa hoạt động chưa đồng bộ: ghép vào thao tác tạo, không thêm thao tác mới', () async {
    final repo = ActivityRepository(api, db);
    final id = await repo.save('f1', draft('2026-12-10'), confirm: false);
    await repo.update('f1', id, draft('2026-12-11', qty: 3), confirm: false);

    final ops = await outbox();
    expect(ops.length, 1);
    expect(ops.single.$1, 'CREATE');
    final body = ops.single.$2['body'] as Map<String, dynamic>;
    expect(body['id'], id);
    expect(body['performed_on'], '2026-12-11');
    expect((body['products'] as List).single['quantity'], '3');
    final row = await (db.select(db.activities)..where((t) => t.id.equals(id))).getSingle();
    expect(row.performedOn, '2026-12-11');
    expect(row.status, 'DRAFT');
  });

  test('sửa hoạt động đã đồng bộ và xác nhận luôn: PUT kèm base_version', () async {
    final repo = ActivityRepository(api, db);
    await db.into(db.activities).insert(ActivitiesCompanion.insert(
          id: 'a1',
          farmId: 'f1',
          typeCode: 'SPRAY',
          typeName: 'Phun thuốc',
          performedOn: '2026-12-10',
          status: 'DRAFT',
          orchardIds: '["o1"]',
          orchardNames: 'Vườn A',
          serverVersion: const Value(42),
          syncState: Value(SyncState.synced.code),
        ));
    await repo.update('f1', 'a1', draft('2026-12-10'), confirm: true);

    final ops = await outbox();
    expect(ops.single.$1, 'UPDATE');
    expect(ops.single.$2['method'], 'PUT');
    expect(ops.single.$2['path'], '/farms/f1/activities/a1');
    expect(ops.single.$2['base_version'], 42);
    expect((ops.single.$2['body'] as Map)['confirm'], true);
    final row = await (db.select(db.activities)..where((t) => t.id.equals('a1'))).getSingle();
    expect(row.status, 'CONFIRMED');
    // Bản do người khác ghi (về máy không kèm body): form phải hỏi server; còn bản này đã có body mới.
    expect(jsonDecode(row.payload)['performed_on'], '2026-12-10');
  });

  test('sửa thu hoạch và khoản chi: cùng id, giữ version server', () async {
    final repo = FinanceRepository(api, db);
    final h = await repo.saveHarvest('f1', orchardId: 'o1', orchardName: 'Vườn A', harvestedOn: '2026-12-12',
        items: {'g1': 500}, confirm: false);
    await repo.saveHarvest('f1', orchardId: 'o1', orchardName: 'Vườn A', harvestedOn: '2026-12-12',
        items: {'g1': 450, 'g2': 30}, confirm: false, editId: h);

    await db.into(db.ledgerRecords).insert(LedgerRecordsCompanion.insert(
          id: 't1',
          farmId: 'f1',
          kind: LedgerKind.financeTxn,
          occurredOn: '2026-12-01',
          status: 'DRAFT',
          title: 'Xăng',
          serverVersion: const Value(7),
          syncState: Value(SyncState.synced.code),
        ));
    await repo.saveTransaction('f1', kind: 'EXPENSE', category: 'FUEL', amount: 250000, occurredOn: '2026-12-01',
        confirm: false, editId: 't1');

    final ops = await outbox();
    expect(ops.map((o) => o.$1), ['CREATE', 'UPDATE']);
    expect((ops[0].$2['body'] as Map)['items'], hasLength(2));
    expect(ops[1].$2['path'], '/farms/f1/finance/transactions/t1');
    expect(ops[1].$2['base_version'], 7);
    final rows = {for (final r in await db.select(db.ledgerRecords).get()) r.id: r};
    expect(rows[h]!.title, 'Thu hoạch 480 kg');
    expect(rows['t1']!.amount, '250000');
    expect(rows['t1']!.serverVersion, 7);
  });
}
