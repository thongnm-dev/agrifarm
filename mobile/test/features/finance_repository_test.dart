import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late FinanceRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FinanceRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), db);
  });

  tearDown(() => db.close());

  Future<List<Map<String, dynamic>>> outbox() async => [
    for (final o in await db.select(db.syncOutbox).get()) jsonDecode(o.payload) as Map<String, dynamic>,
  ];

  test('thu hoạch rồi bán offline: phiếu bán gắn thu hoạch, có tiền cọc, đẩy theo thứ tự', () async {
    final h = await repo.saveHarvest(
      'farm-1',
      orchardId: 'o1',
      orchardName: 'Vườn A',
      harvestedOn: '2026-12-12',
      items: {'g1': 800, 'g2': 300.5},
      confirm: true,
    );
    final buyer = await repo.createBuyer('farm-1', ' Chú Tư ');
    final s = await repo.saveSale(
      'farm-1',
      buyerId: buyer['id'] as String,
      buyerName: 'Chú Tư',
      orchardId: 'o1',
      soldOn: '2026-12-13',
      lumpSum: false,
      lines: const [
        SaleLineDraft(gradeId: 'g1', gradeName: 'Loại 1', weightKg: 800, unitPrice: 95000),
        SaleLineDraft(gradeId: 'g2', gradeName: 'Loại 2', weightKg: 300.5, unitPrice: 70000),
      ],
      harvestIds: [h],
      deposit: 20000000,
      confirm: true,
    );

    final harvests = await repo.watch('farm-1', LedgerKind.harvest).first;
    expect(harvests.single.quantity, '1100.5');
    expect(harvests.single.saleId, s);
    final sales = await repo.watch('farm-1', LedgerKind.sale).first;
    expect(sales.single.amount, '97035000');
    expect(sales.single.title, 'Bán sầu riêng · Chú Tư');
    expect(sales.single.syncState, SyncState.pending.code);

    final ops = await outbox();
    expect(ops.map((o) => o['path']), [
      '/farms/farm-1/harvests',
      '/farms/farm-1/buyers',
      '/farms/farm-1/sales',
    ]);
    final body = ops[2]['body'] as Map<String, dynamic>;
    expect(body['harvest_ids'], [h]);
    expect((body['items'] as List)[1]['amount_vnd'], '21035000');
    expect((body['payments'] as List).single['amount_vnd'], '20000000');

    // Thanh toán thêm: cập nhật trên máy và vào hàng đợi.
    await repo.addPayment('farm-1', s, amount: 50000000, paidOn: '2026-12-14');
    final after = await repo.watch('farm-1', LedgerKind.sale).first;
    expect(money(decodeData(after.single.data)['paid_vnd']), 70000000);
    expect((await outbox()).last['path'], '/farms/farm-1/sales/$s/payments');
  });

  test('khoản chi chung trang trại và dữ liệu server không ghi đè bản chưa đồng bộ', () async {
    final id = await repo.saveTransaction(
      'farm-1',
      kind: 'EXPENSE',
      category: 'ELECTRICITY',
      amount: 1200000,
      occurredOn: '2026-12-02',
      confirm: true,
    );
    var rows = await repo.watch('farm-1', LedgerKind.financeTxn).first;
    expect(rows.single.subtitle, 'Chung trang trại');
    expect(rows.single.direction, 'OUT');
    expect(rows.single.title, 'Điện');

    await repo.saveServerRow(LedgerKind.financeTxn, {
      'id': id,
      'farm_id': 'farm-1',
      'kind': 'EXPENSE',
      'category': 'ELECTRICITY',
      'occurred_on': '2026-12-01',
      'status': 'CONFIRMED',
      'amount_vnd': '1',
      'version': 3,
    });
    rows = await repo.watch('farm-1', LedgerKind.financeTxn).first;
    expect(rows.single.amount, '1200000', reason: 'bản trên máy đang chờ đẩy được giữ nguyên');
  });
}
