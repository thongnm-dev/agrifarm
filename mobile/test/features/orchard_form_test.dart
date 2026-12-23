import 'dart:convert';

import 'package:agrifarm/core/database/app_database.dart' hide Farm, Orchard, OrchardBlock;
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/orchard/presentation/block_form_screen.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_form_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Số cây, giống, năm trồng nhập ngay ở form vườn; không còn bước tạo khu vực.
void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> seed(List<(String, int)> blocks) async {
    await db.into(db.orchards).insert(OrchardsCompanion.insert(
        id: 'o1', farmId: 'f1', name: 'Vườn A', plantedOn: const Value('2019-05-01'), blockCount: Value(blocks.length),
        treeCount: Value(blocks.fold(0, (s, b) => s + b.$2)), serverVersion: const Value(1), syncState: const Value('SYNCED')));
    for (final (name, trees) in blocks) {
      await db.into(db.orchardBlocks).insert(OrchardBlocksCompanion.insert(
          id: name, farmId: 'f1', orchardId: 'o1', name: name, varietyName: const Value('Ri6'), treeCount: Value(trees),
          serverVersion: const Value(1), syncState: const Value('SYNCED')));
    }
  }

  Future<void> open(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/', routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('trang trước'))),
      GoRoute(path: '/orchards/new', builder: (_, _) => const OrchardFormScreen()),
      GoRoute(path: '/orchards/:id', builder: (_, _) => const Scaffold(body: Text('chi tiết'))),
      GoRoute(path: '/orchards/:id/edit', builder: (_, s) => OrchardFormScreen(orchardId: s.pathParameters['id'])),
      GoRoute(
        path: '/orchards/:id/blocks/:blockId',
        builder: (_, s) => BlockFormScreen(orchardId: s.pathParameters['id']!, blockId: s.pathParameters['blockId']!),
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'T', role: 'OWNER')),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    router.push(path);
    await settle(tester);
  }

  Future<List<Map<String, dynamic>>> outbox(WidgetTester tester) async => (await tester.runAsync(() async => [
    for (final o in await db.select(db.syncOutbox).get()) jsonDecode(o.payload) as Map<String, dynamic>,
  ]))!;

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(db.close);
  }

  testWidgets('thêm vườn: nhập số cây, giống ngay trên form', (tester) async {
    await open(tester, '/orchards/new');
    expect(find.textContaining('khu vực'), findsNothing);
    await tester.enterText(find.widgetWithText(TextFormField, 'Tên vườn *'), 'Vườn B');
    await tester.enterText(find.byKey(const Key('tree-count')), '120');
    await tester.enterText(find.byKey(const Key('bearing-count')), '130');
    await tester.tap(find.text('Ri6'));
    await save(tester);
    expect(find.text('Không được lớn hơn 120'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bearing-count')), '100');
    await save(tester);
    expect(find.text('chi tiết'), findsOneWidget);
    final ops = await outbox(tester);
    expect(ops, hasLength(2));
    expect(ops.last['body'], allOf(containsPair('tree_count', 120), containsPair('bearing_count', 100), containsPair('variety_name', 'Ri6')));
    await close(tester);
  });

  testWidgets('sửa vườn: điền sẵn số cây, đổi thì hỏi lý do, ngày trồng cũ được giữ', (tester) async {
    await tester.runAsync(() => seed([('Lô 1', 100)]));
    await open(tester, '/orchards/o1/edit');
    expect(find.text('100'), findsOneWidget);
    expect(find.text('2019'), findsOneWidget);
    expect(find.text('Vì sao số cây thay đổi?'), findsNothing);
    await tester.enterText(find.byKey(const Key('tree-count')), '97');
    await tester.pump();
    await tester.tap(find.text('Cây chết'));
    await save(tester);
    expect(find.text('trang trước'), findsOneWidget);
    final ops = await outbox(tester);
    expect(ops.map((o) => o['path']), isNot(contains('/farms/f1/orchards/o1')));
    expect(ops.last['body'], allOf(containsPair('tree_count', 97), containsPair('reason', 'Cây chết')));
    final o = (await tester.runAsync(() => db.select(db.orchards).getSingle()))!;
    expect((o.treeCount, o.plantedOn), (97, '2019-05-01'));
    await close(tester);
  });

  testWidgets('ô sai đang cuộn khuất vẫn chặn lưu và được cuộn tới', (tester) async {
    await open(tester, '/orchards/new');
    tester.view.physicalSize = const Size(400, 420);
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextFormField, 'Tên vườn *'), 'Vườn B');
    await tester.enterText(find.byKey(const Key('bearing-count')), '10');
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(900);
    await tester.pump();
    await save(tester);
    expect(await outbox(tester), isEmpty);
    expect(find.text('Nhập tổng số cây trước').hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('vườn cũ có hai khu: sửa số cây ở từng khu', (tester) async {
    await tester.runAsync(() => seed([('Lô 1', 100), ('Lô 2', 50)]));
    await open(tester, '/orchards/o1/edit');
    expect(find.byKey(const Key('tree-count')), findsNothing);
    await tester.tap(find.text('Lô 2'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('tree-count')), '48');
    await save(tester);
    expect(find.text('Ri6 · 48 cây'), findsOneWidget);
    await close(tester);
  });
}
