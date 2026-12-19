import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Xác nhận / hủy bản ghi đã lưu (vòng rà soát 4): trước đây app không có chỗ làm hai việc này.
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

  test('xác nhận và hủy hoạt động: đổi trạng thái trên máy, đưa lệnh vào hàng đợi', () async {
    final repo = ActivityRepository(api, db);
    for (final id in ['a1', 'a2']) {
      await db.into(db.activities).insert(ActivitiesCompanion.insert(
            id: id,
            farmId: 'f1',
            typeCode: 'SPRAY',
            typeName: 'Phun thuốc',
            performedOn: '2026-12-10',
            status: id == 'a1' ? 'DRAFT' : 'CONFIRMED',
            orchardIds: '["o1"]',
            orchardNames: 'Vườn A',
            syncState: const Value('SYNCED'),
          ));
    }
    await repo.confirm('f1', 'a1');
    await repo.cancel('f1', 'a2', reason: 'ghi nhầm vườn');

    final rows = {for (final r in await db.select(db.activities).get()) r.id: r};
    expect(rows['a1']!.status, 'CONFIRMED');
    expect(rows['a2']!.status, 'CANCELLED');
    expect(rows['a1']!.syncState, 'PENDING');

    final ops = await outbox();
    expect(ops.map((o) => o.$1), ['ACTION', 'ACTION']);
    expect(ops[0].$2['path'], '/farms/f1/activities/a1/confirm');
    expect(ops[1].$2['path'], '/farms/f1/activities/a2/cancel');
    expect(ops[1].$2['body'], {'reason': 'ghi nhầm vườn'});

    // Bản đã hủy không còn trong danh sách nhật ký.
    final list = await repo.watch('f1').first;
    expect(list.map((e) => e.id), ['a1']);
  });

  test('xác nhận thu hoạch nháp và hủy khoản chi: đúng đường dẫn từng loại', () async {
    final repo = FinanceRepository(api, db);
    final h = await repo.saveHarvest('f1', orchardId: 'o1', orchardName: 'Vườn A', harvestedOn: '2026-12-12',
        items: {'g1': 500}, confirm: false);
    final t = await repo.saveTransaction('f1', kind: 'EXPENSE', category: 'FUEL', amount: 200000,
        occurredOn: '2026-12-12', confirm: true);
    await repo.confirmRecord('f1', LedgerKind.harvest, h);
    await repo.cancelRecord('f1', LedgerKind.financeTxn, t, reason: 'trùng');

    final ops = (await outbox()).where((o) => o.$1 == 'ACTION').toList();
    expect(ops.map((o) => o.$2['path']), ['/farms/f1/harvests/$h/confirm', '/farms/f1/finance/transactions/$t/cancel']);
    final status = {for (final r in await db.select(db.ledgerRecords).get()) r.id: r.status};
    expect(status[h], 'CONFIRMED');
    expect(status[t], 'CANCELLED');
  });
}
