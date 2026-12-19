import 'dart:convert';

import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' show AppDatabase;
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/task/data/task_repository.dart';
import 'package:agrifarm/features/task/domain/task.dart';
import 'package:agrifarm/features/task/presentation/task_providers.dart';
import 'package:agrifarm/features/task/presentation/task_widgets.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

String day(int offset) => DateFormat('yyyy-MM-dd').format(DateTime.now().add(Duration(days: offset)));

FarmTask task(String id, int offset,
        {String? type, String? assignee, String status = 'OPEN', String? time, int? repeat}) =>
    FarmTask(
      id: id,
      farmId: 'f1',
      title: 'Việc $id',
      dueOn: day(offset),
      dueTime: time,
      status: status,
      syncState: SyncState.synced,
      orchardName: 'Vườn A',
      activityTypeCode: type,
      assigneeId: assignee,
      repeatDays: repeat,
    );

void main() {
  group('kho việc trên máy', () {
    late AppDatabase db;
    late TaskRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = TaskRepository(db);
    });
    tearDown(() => db.close());

    test('hoàn tác "Xong" khi lệnh chưa gửi: mở lại việc và xóa lệnh trong hàng đợi', () async {
      await repo.create('f1', TaskDraft(title: 'Kiểm tra máy bơm', dueOn: day(0)));
      // Giả lập việc đã đồng bộ: xóa lệnh tạo, đặt trạng thái đã đồng bộ.
      await db.delete(db.syncOutbox).go();
      await db.customStatement("UPDATE tasks SET sync_state = 'SYNCED'");
      final t = (await repo.watchOpen('f1').first).single;

      await repo.complete(t);
      expect(await repo.watchOpen('f1').first, isEmpty);
      expect(await db.select(db.syncOutbox).get(), hasLength(1));

      expect(await repo.undoComplete(t), isTrue);
      final reopened = (await repo.watchOpen('f1').first).single;
      expect(reopened.id, t.id);
      expect(reopened.syncState, SyncState.synced);
      expect(await db.select(db.syncOutbox).get(), isEmpty);

      // Lệnh đã gửi lên server (không còn trong hàng đợi) thì không hoàn tác được.
      await repo.complete(reopened);
      await db.delete(db.syncOutbox).go();
      expect(await repo.undoComplete(reopened), isFalse);
    });

    test('tạo, sửa gộp vào thao tác tạo, đánh dấu xong thành thao tác riêng', () async {
      final id = await repo.create('f1', TaskDraft(title: 'Phun thuốc', dueOn: day(0), activityTypeCode: 'SPRAY', repeatDays: 14));
      var open = await repo.watchOpen('f1').first;
      expect(open.single.syncState, SyncState.pending);

      await repo.update(open.single, TaskDraft(title: 'Phun thuốc phòng bệnh', dueOn: day(1), activityTypeCode: 'SPRAY'));
      var ops = await db.select(db.syncOutbox).get();
      expect(ops, hasLength(1));
      final body = (jsonDecode(ops.single.payload) as Map)['body'] as Map;
      expect(body['id'], id);
      expect(body['title'], 'Phun thuốc phòng bệnh');
      expect(body['repeat_days'], isNull);

      open = await repo.watchOpen('f1').first;
      await repo.complete(open.single, activityId: 'act-1');
      ops = await db.select(db.syncOutbox).get();
      expect(ops, hasLength(2));
      final p = jsonDecode(ops.last.payload) as Map;
      expect(p['path'], '/farms/f1/tasks/$id/complete');
      expect(p['body'], {'activity_id': 'act-1'});
      expect(await repo.watchOpen('f1').first, isEmpty);
      final closed = await repo.watchClosed('f1').first;
      expect(closed.single.status, 'DONE');
      expect(closed.single.activityId, 'act-1');
    });

    test('sửa việc đã đồng bộ: PUT kèm base_version; server không ghi đè thay đổi chưa đẩy', () async {
      final row = {
        'id': 't1', 'farm_id': 'f1', 'title': 'Bón phân', 'due_on': day(2), 'due_time': '08:00',
        'orchard_id': 'o1', 'orchard_name': 'Vườn B', 'status': 'OPEN', 'version': 9,
      };
      await repo.saveServerTask(row);
      final t = (await repo.watchOne('t1').first)!;
      expect(t.dueTime, '08:00');
      expect((await repo.watchOpen('f1', orchardId: 'o1').first), hasLength(1));
      expect((await repo.watchOpen('f1', orchardId: 'o2', includeFarmWide: false).first), isEmpty);

      await repo.update(t, TaskDraft(title: 'Bón phân nuôi trái', dueOn: day(2), orchardId: 'o1'));
      final p = jsonDecode((await db.select(db.syncOutbox).getSingle()).payload) as Map;
      expect(p['method'], 'PUT');
      expect(p['base_version'], 9);
      await repo.saveServerTask({...row, 'title': 'Từ server', 'version': 10});
      expect((await repo.watchOne('t1').first)!.title, 'Bón phân nuôi trái');
    });
  });

  test('nhãn hạn', () {
    expect(dueLabel(task('a', 0)), 'Hôm nay');
    expect(dueLabel(task('a', 1)), 'Ngày mai');
    expect(dueLabel(task('a', -3)), 'Quá hạn 3 ngày');
    expect(dueLabel(task('a', -3, status: 'DONE')), isNot(contains('Quá hạn')));
    expect(taskSubtitle(task('a', 0, time: '16:00', repeat: 14)), 'Vườn A · 16:00 · lặp 14 ngày');
    expect(task('a', -1).isDue(), isTrue);
    expect(task('a', 1).isDue(), isFalse);
  });

  Widget app(Widget child, {String role = 'OWNER', required List<FarmTask> tasks}) => ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: role)),
          currentUserIdProvider.overrideWithValue('u-me'),
          openTasksProvider.overrideWith((ref, _) => Stream.value(tasks)),
        ],
        child: MaterialApp(theme: buildTheme(), home: Scaffold(body: ListView(children: [child]))),
      );

  testWidgets('Công việc sắp tới: ba việc gần nhất, Ghi nhận chỉ với việc tới hạn', (tester) async {
    await tester.pumpWidget(app(const UpcomingTasksCard(), tasks: [
      task('1', 0, type: 'SPRAY', time: '16:00'),
      task('2', 1, type: 'FERTILIZE'),
      task('3', 5),
      task('4', 9),
    ]));
    await tester.pumpAndSettle();
    expect(find.text('Công việc sắp tới'), findsOneWidget);
    expect(find.text('Việc 1'), findsOneWidget);
    expect(find.text('Việc 3'), findsOneWidget);
    expect(find.text('Việc 4'), findsNothing);
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Ngày mai'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Ghi nhận'), findsOneWidget);
    expect(find.text('Thêm việc'), findsOneWidget);
  });

  testWidgets('công nhân: không có nút với việc giao cho người khác, không thêm việc', (tester) async {
    await tester.pumpWidget(app(const UpcomingTasksCard(), role: 'WORKER', tasks: [
      task('1', 0, type: 'SPRAY', assignee: 'u-other'),
      task('2', -1, assignee: 'u-me'),
    ]));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Ghi nhận'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Xong'), findsOneWidget);
    expect(find.text('Quá hạn 1 ngày'), findsOneWidget);
    expect(find.text('Thêm việc'), findsNothing);
  });

  testWidgets('công nhân không có việc: ẩn khối', (tester) async {
    await tester.pumpWidget(app(const UpcomingTasksCard(), role: 'WORKER', tasks: const []));
    await tester.pumpAndSettle();
    expect(find.text('Công việc sắp tới'), findsNothing);
  });

  testWidgets('Nhắc nhở hôm nay: chỉ việc tới hạn và quá hạn', (tester) async {
    await tester.pumpWidget(app(const TodayRemindersCard(), tasks: [task('1', -2), task('2', 0), task('3', 1)]));
    await tester.pumpAndSettle();
    expect(find.text('Nhắc nhở hôm nay'), findsOneWidget);
    expect(find.text('Việc 1'), findsOneWidget);
    expect(find.text('Việc 2'), findsOneWidget);
    expect(find.text('Việc 3'), findsNothing);
  });

  testWidgets('Nhắc nhở hôm nay: ẩn khi không có việc tới hạn', (tester) async {
    await tester.pumpWidget(app(const TodayRemindersCard(), tasks: [task('3', 1)]));
    await tester.pumpAndSettle();
    expect(find.text('Nhắc nhở hôm nay'), findsNothing);
  });
}
