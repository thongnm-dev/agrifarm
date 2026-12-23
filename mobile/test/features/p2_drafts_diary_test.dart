import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart' hide Farm, Orchard, OrchardBlock;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/activity/data/activity_repository.dart';
import 'package:agrifarm/features/activity/domain/activity.dart';
import 'package:agrifarm/features/activity/presentation/activity_form_screen.dart';
import 'package:agrifarm/features/activity/presentation/activity_list.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/drafts/presentation/drafts_screen.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/guest/data/local_books.dart';
import 'package:agrifarm/features/guest/presentation/guest_providers.dart';
import 'package:agrifarm/features/inventory/data/purchase_repository.dart';
import 'package:agrifarm/features/inventory/presentation/purchases_screen.dart';
import 'package:agrifarm/features/iot/data/iot_repository.dart';
import 'package:agrifarm/features/notifications/notifications_screen.dart';
import 'package:agrifarm/features/task/presentation/task_providers.dart';
import 'package:agrifarm/features/weather/data/weather_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Bản nháp một chỗ (UX-07), sửa nháp phiếu bán và phiếu nhập (UX-08), chuông (UX-11), lọc nhật ký (UX-12),
/// ghi hoạt động theo khu (UX-13).
void main() {
  late AppDatabase db;
  late ApiClient api;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = ApiClient(storage: TokenStorage(), onSessionExpired: () {});
  });

  Future<List<Map<String, dynamic>>> outbox() async => [
    for (final o in await db.select(db.syncOutbox).get()) {'op': o.operation, ...jsonDecode(o.payload) as Map<String, dynamic>},
  ];

  SaleLineDraft line(double kg) => SaleLineDraft(gradeId: 'g1', gradeName: 'Loại 1', weightKg: kg, unitPrice: 50000);

  ActivityDraft activity(String date, {List<({String id, String name})> blocks = const []}) => ActivityDraft(
    activityTypeId: 't1', activityTypeCode: 'SPRAY', activityTypeName: 'Phun thuốc', performedOn: date, //
    orchardIds: const ['o1'], orchardNames: const ['Vườn A'], blocks: blocks,
    labors: const [LaborDraft(workdays: 1, rateVnd: 300000)],
  );

  Future<void> seedOrchards() async {
    for (final (id, name) in [('o1', 'Vườn A'), ('o2', 'Vườn B')]) {
      await db.into(db.orchards).insert(OrchardsCompanion.insert(
          id: id, farmId: 'f1', name: name, areaHa: const Value('4'), displayStatus: const Value('ACTIVE')));
    }
    for (final (id, area) in [('b1', '1'), ('b2', '3')]) {
      await db.into(db.orchardBlocks).insert(
          OrchardBlocksCompanion.insert(id: id, farmId: 'f1', orchardId: 'o1', name: 'Khu ${id[1]}', areaHa: Value(area)));
    }
  }

  group('dữ liệu', () {
    tearDown(() => db.close());

    test('sửa phiếu bán nháp chưa đồng bộ: thay thao tác tạo, giữ tiền cọc và thao tác thanh toán', () async {
      final repo = FinanceRepository(api, db);
      for (final h in ['h1', 'h2']) {
        await db.into(db.ledgerRecords).insert(LedgerRecordsCompanion.insert(
            id: h, farmId: 'f1', kind: LedgerKind.harvest, occurredOn: '2026-12-01', status: 'CONFIRMED', title: ''));
      }
      final id = await repo.saveSale('f1',
          soldOn: '2026-12-01', lumpSum: false, lines: [line(100)], harvestIds: ['h1'], deposit: 1000000, confirm: false);
      await repo.addPayment('f1', id, amount: 500000, paidOn: '2026-12-02');
      await repo.saveSale('f1',
          soldOn: '2026-12-03', lumpSum: false, lines: [line(120)], harvestIds: ['h2'], confirm: true, editId: id);

      final ops = await outbox();
      expect(ops.map((o) => o['path']), ['/farms/f1/sales', '/farms/f1/sales/$id/payments']);
      final body = ops.first['body'] as Map;
      expect((body['sold_on'], body['confirm'], (body['payments'] as List).length), ('2026-12-03', true, 1));
      expect((ops.last['body'] as Map)['amount_vnd'], '500000');
      expect((ops.last['body'] as Map).containsKey('sold_on'), isFalse);

      final row = await repo.watchOne(id).first;
      final data = jsonDecode(row!.data) as Map;
      expect((row.status, row.amount, money(data['paid_vnd']), (data['payments'] as List).length), ('CONFIRMED', '6000000', 1500000, 2));
      final sold = {for (final r in await db.select(db.ledgerRecords).get()) r.id: r.saleId};
      expect((sold['h1'], sold['h2']), (null, id));
    });

    test('sửa phiếu bán nháp đã có trên máy chủ: gửi PUT kèm version', () async {
      final repo = FinanceRepository(api, db);
      await repo.saveServerRow(LedgerKind.sale, {
        'id': 's1', 'farm_id': 'f1', 'sold_on': '2026-12-01', 'status': 'DRAFT', 'sale_type': 'BY_WEIGHT', 'total_vnd': '5000000',
        'total_kg': '100', 'paid_vnd': '200000', 'payments': [{'id': 'p1', 'amount_vnd': '200000'}], 'version': 7,
      });
      await repo.saveSale('f1', soldOn: '2026-12-01', lumpSum: false, lines: [line(90)], confirm: false, editId: 's1');
      final op = (await outbox()).single;
      expect((op['method'], op['path'], op['base_version']), ('PUT', '/farms/f1/sales/s1', 7));
      expect((op['body'] as Map).containsKey('payments'), isFalse);
      expect(money((jsonDecode((await repo.watchOne('s1').first)!.data) as Map)['paid_vnd']), 200000);
    });

    test('hoạt động theo khu: gửi block_id, tên khu hiện trên nhật ký', () async {
      final repo = ActivityRepository(api, db);
      final id = await repo.save('f1', activity('2026-12-10', blocks: [(id: 'b1', name: 'Khu 1'), (id: 'b2', name: 'Khu 2')]), confirm: true);
      expect(((await outbox()).single['body'] as Map)['targets'], [
        {'orchard_id': 'o1', 'block_id': 'b1'},
        {'orchard_id': 'o1', 'block_id': 'b2'},
      ]);
      final e = await repo.findById(id);
      expect((e!.orchardNames, e.orchardIds.length), ('Vườn A (Khu 1, Khu 2)', 1));

      await repo.saveServerActivity({
        'id': 'x', 'farm_id': 'f1', 'activity_type_code': 'SPRAY', 'activity_type_name': 'Phun thuốc', 'performed_on': '2026-12-11',
        'status': 'CONFIRMED', 'version': 1,
        'targets': [
          {'orchard_id': 'o1', 'orchard_name': 'Vườn A', 'block_name': 'Khu 2'},
          {'orchard_id': 'o2', 'orchard_name': 'Vườn B', 'block_name': null},
        ],
      });
      expect((await repo.findById('x'))!.orchardNames, 'Vườn A (Khu 2), Vườn B');
    });

    test('dùng không đăng nhập: chi phí theo khu vẫn tính đủ cho vườn', () async {
      await seedOrchards();
      await ActivityRepository(api, db).save('f1', activity('2026-12-10', blocks: [(id: 'b1', name: 'Khu 1'), (id: 'b2', name: 'Khu 2')]), confirm: true);
      final books = await LocalBooks.load(db, 'f1', now: DateTime(2026, 12, 20));
      expect(money(books.summary(books.scope('year', orchardId: 'o1'))['expense_vnd']), 300000);
    });

    test('dùng không đăng nhập: sửa phiếu nhập nháp thay thao tác tạo', () async {
      final repo = PurchaseRepository(db);
      PurchaseLineDraft item(double q) => PurchaseLineDraft(
          productId: 'p1', productName: 'NPK', quantity: q, unitId: 'u1', unitCode: 'kg', unitPrice: 20000, baseQuantity: q);
      final id = await repo.save(farmId: 'f1', purchasedOn: '2026-12-01', openingBalance: false, lines: [item(5)], confirm: false);
      await repo.updateLocal('f1', id,
          purchaseBody(id: id, purchasedOn: '2026-12-02', openingBalance: false, lines: [item(8)], confirm: true));
      final op = (await outbox()).single;
      final p = (await LocalBooks.load(db, 'f1')).purchases().single;
      expect((op['op'], p['status'], p['purchased_on'], p['total_vnd']), ('CREATE', 'CONFIRMED', '2026-12-02', 160000));
    });
  });

  group('màn hình', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> open(WidgetTester tester, Widget screen, {String role = 'OWNER', List<Map<String, dynamic>> purchases = const []}) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'T', role: role)),
          currentUserIdProvider.overrideWithValue('u1'),
          isGuestProvider.overrideWithValue(false),
          purchasesProvider.overrideWith((ref) async => purchases),
          expiringLotsProvider.overrideWith((ref) async => const []),
          iotOverviewProvider.overrideWith((ref) async => null),
          weatherOverviewProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(home: screen),
      ));
      await settle(tester);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(db.close);
    }

    Future<void> seedDrafts() async {
      await seedOrchards();
      await ActivityRepository(api, db).save('f1', activity('2026-12-10'), confirm: false);
      final fin = FinanceRepository(api, db);
      await fin.saveHarvest('f1', orchardId: 'o2', orchardName: 'Vườn B', harvestedOn: '2026-12-11', items: {'g1': 600}, confirm: false);
      await fin.saveTransaction('f1', kind: 'EXPENSE', category: 'FUEL', amount: 90000, occurredOn: '2026-12-12', confirm: false);
    }

    const draftPurchase = {'id': 'q1', 'status': 'DRAFT', 'purchased_on': '2026-12-09', 'supplier_name': 'Đại lý Hai Lúa', 'total_vnd': '500000'};

    testWidgets('màn Bản nháp gom mọi loại, lọc theo vườn', (tester) async {
      await tester.runAsync(seedDrafts);
      await open(tester, const DraftsScreen(), purchases: [draftPurchase, {...draftPurchase, 'id': 'q2', 'status': 'CONFIRMED'}]);
      expect(find.text('Bản nháp (4)'), findsOneWidget);
      for (final t in ['Nhật ký', 'Thu hoạch', 'Thu chi', 'Nhập kho', 'Đại lý Hai Lúa']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Phiếu bán'), findsNothing);
      await close(tester);
    });

    testWidgets('màn Bản nháp mở theo vườn chỉ hiện nháp của vườn đó', (tester) async {
      await tester.runAsync(seedDrafts);
      await open(tester, const DraftsScreen(orchardId: 'o2'), purchases: [draftPurchase]);
      expect(find.text('Bản nháp (1)'), findsOneWidget);
      expect(find.text('Nhật ký'), findsNothing);
      await close(tester);
    });

    testWidgets('chuông báo nháp cần duyệt, kho âm và lỗi đồng bộ cho chủ vườn', (tester) async {
      await tester.runAsync(() async {
        await seedDrafts();
        await db.into(db.products).insert(ProductsCompanion.insert(
            id: 'p1', farmId: 'f1', categoryId: 'k', name: 'Aliette', baseUnitCode: const Value('g'), stockQty: const Value('-200')));
        final first = (await db.select(db.syncOutbox).get()).first;
        await (db.update(db.syncOutbox)..where((t) => t.seq.equals(first.seq)))
            .write(SyncOutboxCompanion(state: Value(SyncState.failed.code)));
      });
      await open(tester, const NotificationsScreen());
      expect(find.text('3 bản nháp chưa xác nhận'), findsOneWidget);
      expect(find.text('1 nhật ký · 1 thu hoạch · 1 thu chi'), findsOneWidget);
      expect(find.text('Aliette'), findsOneWidget);
      expect(find.text('1 bản ghi chưa lưu được lên máy chủ'), findsOneWidget);
      await close(tester);
    });

    testWidgets('chuông của công nhân không có mục cần duyệt', (tester) async {
      await tester.runAsync(seedDrafts);
      await open(tester, const NotificationsScreen(), role: 'WORKER');
      expect(find.textContaining('bản nháp'), findsNothing);
      await close(tester);
    });

    testWidgets('nhật ký có thu hoạch, lọc theo vườn và khoảng ngày', (tester) async {
      final now = DateTime.now();
      final lastMonth = DateTime(now.year, now.month - 1, 15);
      await tester.runAsync(() async {
        await seedOrchards();
        final repo = ActivityRepository(api, db);
        await repo.save('f1', activity(isoDate(now)), confirm: true);
        await FinanceRepository(api, db)
            .saveHarvest('f1', orchardId: 'o2', orchardName: 'Vườn B', harvestedOn: isoDate(lastMonth), items: {'g1': 600}, confirm: true);
      });
      await open(tester, const ActivityLogScreen());
      expect(find.byType(ActivityTimelineRow), findsOneWidget);
      expect(find.byType(HarvestTimelineRow), findsOneWidget);
      expect(find.text('600 kg'), findsOneWidget);

      await tester.tap(find.text('Mọi ngày'));
      await settle(tester);
      await tester.tap(find.text('Tháng trước'));
      await settle(tester);
      expect(find.byType(ActivityTimelineRow), findsNothing);
      expect(find.byType(HarvestTimelineRow), findsOneWidget);

      await tester.tap(find.text('Tất cả vườn'));
      await settle(tester);
      await tester.tap(find.text('Vườn A').last);
      await settle(tester);
      expect(find.text('Không có bản ghi nào'), findsOneWidget);
      await tester.tap(find.text('Bỏ lọc'));
      await settle(tester);
      expect(find.byType(ActivityTimelineRow), findsOneWidget);
      expect(find.byType(HarvestTimelineRow), findsOneWidget);
      await close(tester);
    });

    testWidgets('form ghi hoạt động: hỏi khu vực khi vườn có từ hai khu', (tester) async {
      await tester.runAsync(seedOrchards);
      await open(tester, const ActivityFormScreen(typeCode: 'SPRAY', orchardId: 'o1'));
      expect(find.text('Cả vườn'), findsOneWidget);
      expect(find.text('Khu 2'), findsOneWidget);
      // Chọn thêm vườn thứ hai thì không hỏi khu nữa.
      await tester.tap(find.text('Vườn B'));
      await settle(tester);
      expect(find.text('Cả vườn'), findsNothing);
      await close(tester);
    });
  });
}
