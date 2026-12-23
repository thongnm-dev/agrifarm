import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart' hide Farm, OrchardBlock;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/catalog/data/catalog_repository.dart';
import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:agrifarm/features/crop_cycle/data/crop_cycle_repository.dart';
import 'package:agrifarm/features/crop_cycle/presentation/close_cycle_screen.dart';
import 'package:agrifarm/features/crop_cycle/presentation/crop_cycle_card.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/finance_providers.dart';
import 'package:agrifarm/features/inventory/presentation/stock_count_screen.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart' hide Orchard;
import 'package:agrifarm/features/shared_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Các việc trước đây app không làm được dù máy chủ có sẵn: chốt mùa vụ, kiểm kê, sửa sản phẩm, sửa khu vực.
void main() {
  late AppDatabase db;
  late ApiClient api;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = ApiClient(storage: TokenStorage(), onSessionExpired: () {});
  });

  Future<List<Map<String, dynamic>>> outbox() async => [
    for (final o in await db.select(db.syncOutbox).get())
      {'op': o.operation, 'type': o.entityType, ...jsonDecode(o.payload) as Map<String, dynamic>},
  ];

  Future<void> seedSeason() async {
    await db.into(db.orchards).insert(OrchardsCompanion.insert(id: 'o1', farmId: 'f1', name: 'Vườn A', displayStatus: const Value('ACTIVE')));
    await db.into(db.cropCycles).insert(CropCyclesCompanion.insert(
        id: 'c1', farmId: 'f1', orchardId: 'o1', name: 'Vụ 2025-2026', startDate: '2026-01-05', currentStageCode: const Value('HARVEST')));
    for (final (i, (code, name)) in [('POST_HARVEST', 'Sau thu hoạch'), ('HARVEST', 'Thu hoạch')].indexed) {
      await db.into(db.catalogItems).insert(CatalogItemsCompanion.insert(
          id: 'g$i', farmId: 'f1', kind: 'growth_stage', code: Value(code), name: name, sortOrder: Value(i)));
    }
  }

  group('dữ liệu', () {
    tearDown(() => db.close());

    test('chốt vụ: khóa ngày trong vụ, vườn về Chuẩn bị, gửi lệnh close', () async {
      await seedSeason();
      final repo = CropCycleRepository(api, db);
      expect(await repo.closedCycleAt(['o1'], '2026-03-01'), isNull);
      await db.into(db.ledgerRecords).insert(LedgerRecordsCompanion.insert(
          id: 'r1', farmId: 'f1', kind: 'harvest', orchardId: const Value('o1'), occurredOn: '2026-03-01', status: 'DRAFT', title: ''));
      expect(await repo.draftsInSeason('o1', '2026-01-05', '2026-02-28'), 0);
      expect(await repo.draftsInSeason('o1', '2026-01-05', '2026-06-01'), 1);

      await repo.closeCycle(farmId: 'f1', cycle: (await repo.watchForOrchard('o1').first).single, endDate: '2026-06-01');
      final op = (await outbox()).single;
      expect((op['op'], op['path']), ('ACTION', '/farms/f1/crop-cycles/c1/close'));
      expect(op['body'], {'end_date': '2026-06-01'});
      expect((await db.select(db.orchards).getSingle()).displayStatus, 'PREPARING');
      expect((await repo.closedCycleAt(['o1'], '2026-06-01'))?.name, 'Vụ 2025-2026');
      expect(await repo.closedCycleAt(['o1'], '2026-06-02'), isNull);
      // Tạo được vụ mới ngay.
      await repo.createCycle(farmId: 'f1', orchardId: 'o1', name: 'Vụ 2026-2027', startDate: '2026-06-02');
      expect((await repo.watchOpenByOrchard('f1').first)['o1']!.name, 'Vụ 2026-2027');
    });

    test('sửa khu vực đã đồng bộ: thông tin đi bằng PUT, số cây thành mốc mới', () async {
      final repo = OrchardRepository(api, db);
      await db.into(db.orchards).insert(OrchardsCompanion.insert(id: 'o1', farmId: 'f1', name: 'A', treeCount: const Value(100), bearingCount: const Value(80)));
      await repo.saveServerBlock({
        'id': 'b1', 'farm_id': 'f1', 'orchard_id': 'o1', 'name': 'Khu 1', 'variety_name': 'Ri6', 'area_ha': '1.0000', //
        'planted_year': 2018, 'tree_count': 100, 'bearing_count': 80, 'version': 7,
      });
      Future<OrchardBlock> block() async => (await repo.watchBlocks('o1').first).single;
      BlockDraft draft({String? variety = 'Ri6', int trees = 100}) =>
          BlockDraft(name: 'Khu 1', varietyName: variety, areaHa: '1.0000', plantedYear: 2018, treeCount: trees, bearingCount: 80);

      await repo.updateBlock('f1', await block(), draft());
      expect(await outbox(), isEmpty, reason: 'không đổi gì thì không gửi');
      await repo.updateBlock('f1', await block(), draft(trees: 97), treeCountReason: 'Cây chết');
      expect((await block()).syncState.code, 'SYNCED');
      await repo.updateBlock('f1', await block(), draft(variety: 'Dona', trees: 97));
      final ops = await outbox();
      expect(ops.map((o) => (o['method'], o['path'])), [
        ('POST', '/farms/f1/orchards/o1/blocks/b1/tree-counts'),
        ('PUT', '/farms/f1/orchards/o1/blocks/b1'),
      ]);
      expect(ops[0]['body'], containsPair('reason', 'Cây chết'));
      expect(ops[1]['body'], {'name': 'Khu 1', 'variety_name': 'Dona', 'area_ha': '1.0000', 'planted_year': 2018});
      expect(ops[1]['base_version'], 7);
      expect((await db.select(db.orchards).getSingle()).treeCount, 97);
    });

    test('sửa khu vực chưa lên máy chủ: gộp cả số cây vào thao tác tạo', () async {
      final repo = OrchardRepository(api, db);
      final o = await repo.createOrchard('f1', const OrchardDraft(name: 'A'));
      await repo.createBlock('f1', o, const BlockDraft(name: 'Khu 1', treeCount: 10));
      final b = (await repo.watchBlocks(o).first).single;
      await repo.updateBlock('f1', b, const BlockDraft(name: 'Khu 1', varietyName: 'Ri6', treeCount: 12, bearingCount: 5));
      final ops = await outbox();
      expect(ops, hasLength(2));
      expect(ops.last['body'], allOf(containsPair('id', b.id), containsPair('tree_count', 12), containsPair('variety_name', 'Ri6')));
    });

    test('sửa sản phẩm: PUT kèm version, giữ tồn kho; đổi nhóm thì bỏ thông tin thuốc', () async {
      final repo = CatalogRepository(api, db);
      await db.into(db.products).insert(ProductsCompanion.insert(
          id: 'p1', farmId: 'f1', categoryId: 'k1', categoryCode: const Value('PESTICIDE'), name: 'Thuốc', stockQty: const Value('12.5'),
          phiDays: const Value(7), serverVersion: const Value(3), syncState: const Value('SYNCED')));
      Future<ProductInfo> product() async => (await repo.watchProducts('f1').first).single;
      const g = UnitInfo(id: 'g', code: 'g', name: 'gam', dimension: 'MASS');
      await repo.updateProduct(
        farmId: 'f1', product: await product(), name: 'Aliette', baseUnit: g, phiDays: 14, //
        category: const CatalogEntry(id: 'k1', code: 'PESTICIDE', name: 'Thuốc'),
        conversions: const [UnitConversion(unitId: 'goi', unitCode: 'goi', factorToBase: 100)],
      );
      var p = await product();
      expect((p.name, p.phiDays, p.stockQty, p.conversions.single.factorToBase), ('Aliette', 14, 12.5, 100));
      final op = (await outbox()).single;
      expect((op['method'], op['base_version'], (op['body'] as Map)['pesticide']['phi_days']), ('PUT', 3, 14));
      expect(await repo.isProductUsed(p), isTrue);

      await repo.updateProduct(
        farmId: 'f1', product: p, name: 'Aliette', baseUnit: g, phiDays: 14, conversions: const [], //
        category: const CatalogEntry(id: 'k2', code: 'OTHER', name: 'Khác'),
      );
      p = await product();
      expect((p.categoryCode, p.phiDays), ('OTHER', null));
      expect(((await outbox()).single['body'] as Map)['pesticide'], isNull);
    });
  });

  group('màn hình', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> open(WidgetTester tester, String path, {String role = 'OWNER'}) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: '/', routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: CropCycleCard(orchardId: 'o1'))),
        GoRoute(path: '/orchards/:id/close-season', builder: (_, s) => CloseCycleScreen(orchardId: s.pathParameters['id']!)),
        GoRoute(path: '/count', builder: (_, _) => const StockCountScreen(productId: 'p1')),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'T', role: role)),
          warehousesProvider.overrideWith((ref) async => const []),
          dashboardDataProvider.overrideWith((ref, k) async => Cached({
            'summary': {'revenue_vnd': 50000000, 'expense_vnd': 20000000, 'profit_vnd': 30000000},
            'harvest_kg': '1200',
          }, DateTime.now())),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      if (path != '/') router.push(path);
      await settle(tester);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(db.close);
    }

    testWidgets('chủ vườn chốt vụ từ thẻ mùa vụ, xem số liệu trước khi chốt', (tester) async {
      await tester.runAsync(seedSeason);
      await open(tester, '/');
      await tester.tap(find.text('Chốt mùa vụ'));
      await settle(tester);
      expect(find.text('1.200 kg'), findsOneWidget);
      expect(find.text('30.000.000đ'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Chốt mùa vụ'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Chốt'));
      await settle(tester);
      await settle(tester);
      expect(find.text('Tạo mùa vụ'), findsOneWidget);
      expect(find.text('Vụ 2025-2026 đã chốt ngày ${formatDate(isoDate(DateTime.now()))}'), findsOneWidget);
      await close(tester);
    });

    testWidgets('quản lý không thấy nút chốt vụ', (tester) async {
      await tester.runAsync(seedSeason);
      await open(tester, '/', role: 'MANAGER');
      expect(find.text('Chuyển giai đoạn'), findsOneWidget);
      expect(find.text('Chốt mùa vụ'), findsNothing);
      await close(tester);
    });

    testWidgets('kiểm kê: bắt buộc lý do, đổi gói sang gam, lưu phần chênh', (tester) async {
      await tester.runAsync(() async {
        await db.into(db.units).insert(UnitsCompanion.insert(id: 'g', code: 'g', name: 'gam', dimension: 'MASS'));
        await db.into(db.units).insert(UnitsCompanion.insert(id: 'goi', code: 'goi', name: 'gói', dimension: 'COUNT'));
        await db.into(db.products).insert(ProductsCompanion.insert(
            id: 'p1', farmId: 'f1', categoryId: 'k1', name: 'Aliette', baseUnitId: const Value('g'), baseUnitCode: const Value('g'),
            stockQty: const Value('-200'), conversionsJson: const Value('[{"unit_id":"goi","unit_code":"goi","factor_to_base":"100"}]')));
      });
      await open(tester, '/count');
      expect(find.text('-200 g'), findsOneWidget);
      expect(find.text('Nhập kho bù'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '3');
      await tester.tap(find.text('g').last);
      await settle(tester);
      await tester.tap(find.text('gói').last);
      await settle(tester);
      expect(find.text('Thừa 500 g so với sổ'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await settle(tester);
      expect(find.text('Chọn một lý do'), findsOneWidget);
      await tester.tap(find.text('Ghi sai trước đó'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await settle(tester);
      final ops = (await tester.runAsync(outbox))!;
      expect(ops.single['body'], allOf(containsPair('counted_quantity', '300.0'), containsPair('local_diff', 500.0)));
      expect((await tester.runAsync(() => db.select(db.products).getSingle()))!.stockQty, '300.0');
      await close(tester);
    });
  });
}
