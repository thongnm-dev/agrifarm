import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/iot/data/irrigation_repository.dart';
import 'package:agrifarm/features/iot/domain/iot.dart';
import 'package:agrifarm/features/iot/domain/irrigation.dart';
import 'package:agrifarm/features/iot/presentation/irrigation_widgets.dart';
import 'package:agrifarm/features/iot/presentation/rule_screens.dart';
import 'package:agrifarm/features/members/domain/member.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Một vùng tưới giống phản hồi GET /iot/zones (số thập phân dạng chuỗi).
Map<String, dynamic> zoneJson({
  String id = 'z1',
  bool online = true,
  String panel = 'AUTO',
  bool running = false,
  bool canStart = true,
  String? blocked,
  int usedToday = 0,
  Map<String, dynamic>? pending,
  Map<String, dynamic>? rule,
}) => {
  'rule': rule,
  'id': id,
  'name': 'Vùng tưới 1',
  'orchard_id': 'o1',
  'orchard_name': 'Vườn A',
  'block_ids': ['b1'],
  'block_names': ['Lô 1'],
  'pump_id': 'p1',
  'pump_name': 'Bơm giếng',
  'device_id': 'd1',
  'device_name': 'Tủ vườn A',
  'valve_channel': 'valve1',
  'max_run_sec': 900,
  'daily_max_sec': 2700,
  'daily_max_starts': 3,
  'max_liters': null,
  'sensor_ids': ['s1'],
  'device_online': online,
  'panel_mode': panel,
  'estop': false,
  'state_at': DateTime.now().toUtc().toIso8601String(),
  'valve_open': running,
  'pump_on': running,
  'running': running
      ? {
          'id': 'r1',
          'zone_id': id,
          'zone_name': 'Vùng tưới 1',
          'source': 'MANUAL',
          'started_by': 'Anh Ba',
          'started_at': DateTime.now().subtract(const Duration(minutes: 4)).toUtc().toIso8601String(),
          'planned_sec': 600,
          'ended_at': null,
          'actual_sec': null,
          'liters': null,
          'end_reason': null,
        }
      : null,
  'pending_command': pending,
  'used_today_sec': usedToday,
  'starts_today': usedToday > 0 ? 1 : 0,
  'soil_moisture': '23.5',
  'moisture_at': DateTime.now().toUtc().toIso8601String(),
  'moisture_level': 'LOW',
  'threshold_low': '25',
  'threshold_high': '40',
  'can_start': canStart,
  'blocked_reason': blocked,
};

IotDevice controller({String panel = 'AUTO', bool estop = false}) => IotDevice.fromJson({
  'id': 'd1',
  'serial': 'AF-1',
  'name': 'Tủ vườn A',
  'online': true,
  'sample_sec': 300,
  'sensor_count': 1,
  'panel_mode': panel,
  'estop': estop,
  'outputs': [
    {'ch': 'pump1', 'type': 'PUMP', 'on': false},
    {'ch': 'valve1', 'type': 'VALVE', 'on': false},
  ],
});

void main() {
  group('domain', () {
    test('đọc vùng tưới, lệnh và lần tưới', () {
      final z = IrrigationZone.fromJson(zoneJson(running: true, usedToday: 600));
      expect(z.isRunning, isTrue);
      expect(z.running!.plannedSec, 600);
      expect(z.soilMoisture, 23.5);
      expect(z.location, 'Vườn A · Lô 1');
      // Còn 2700-600 = 2100 giây trong ngày, nhưng một lần tối đa 900 giây.
      expect(z.remainingTodaySec, 900);
      expect(IrrigationZone.fromJson(zoneJson(usedToday: 2400)).remainingTodaySec, 300);

      final cmd = IrrigationCommand.fromJson({
        'id': 'c1',
        'zone_id': 'z1',
        'action': 'START',
        'duration_sec': 600,
        'status': 'REJECTED',
        'reason': 'PANEL_NOT_AUTO',
        'created_at': '2026-12-16T07:00:00Z',
      });
      expect(cmd.failed, isTrue);
      expect(cmd.failureText, 'Công tắc tủ điện không ở vị trí Tự động');
      final expired = IrrigationCommand.fromJson({
        'id': 'c2',
        'action': 'START',
        'status': 'EXPIRED',
        'created_at': '2026-12-16T07:00:00Z',
      });
      expect(expired.failureText, contains('không phản hồi'));

      final list = ZoneList.fromJson({'items': [zoneJson()], 'can_control': true});
      expect(list.canControl, isTrue);
      expect(list.zones.single.canStart, isTrue);
    });

    test('thời lượng và trạng thái', () {
      expect(formatDuration(45), '45 giây');
      expect(formatDuration(600), '10 phút');
      expect(formatDuration(3900), '1 giờ 5 phút');
      expect(formatDuration(7200), '2 giờ');

      final now = DateTime.now();
      expect(zoneStatus(IrrigationZone.fromJson(zoneJson(online: false)), now: now).$1, 'Mất kết nối');
      expect(zoneStatus(IrrigationZone.fromJson(zoneJson(running: true)), now: now).$1, startsWith('Đang tưới · còn'));
      expect(zoneStatus(IrrigationZone.fromJson(zoneJson()), now: now).$1, 'Đang tắt');
      final pending = zoneJson(pending: {
        'id': 'c1',
        'action': 'START',
        'status': 'PENDING',
        'created_at': now.toUtc().toIso8601String(),
      });
      expect(zoneStatus(IrrigationZone.fromJson(pending), now: now).$1, 'Đang gửi lệnh bật');
    });

    test('địa chỉ WebSocket theo API', () {
      expect(liveUri('http://10.0.2.2:8081/api/v1', 'f1').toString(), 'ws://10.0.2.2:8081/api/v1/farms/f1/iot/live');
      expect(liveUri('https://api.agrifarm.vn/api/v1', 'f1').toString(), 'wss://api.agrifarm.vn/api/v1/farms/f1/iot/live');
    });

    test('thiết bị báo trạng thái tủ điện và đầu ra', () {
      final d = controller(panel: 'MANUAL');
      expect(d.isController, isTrue);
      expect(d.panelMode, 'MANUAL');
      expect(d.outputs.where((o) => o.isPump).single.channel, 'pump1');
    });

    test('thành viên có quyền điều khiển tưới', () {
      final m = Member.fromJson({'id': 'm1', 'full_name': 'Anh Ba', 'role': 'WORKER', 'can_control_irrigation': true});
      expect(m.canControlIrrigation, isTrue);
      expect(Member.fromJson({'id': 'm2', 'role': 'VIEWER'}).canControlIrrigation, isFalse);
    });
  });

  group('khối tưới trên tab IoT', () {
    Widget app(ZoneList list, {List<IotDevice>? devices, bool stale = false}) => ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'Trang trại', role: 'WORKER')),
        zonesProvider.overrideWith((ref) async => Cached(list, DateTime.now(), stale: stale)),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: ListView(children: [IrrigationSection(orchardId: 'o1', devices: devices ?? [controller()])]),
        ),
      ),
    );

    testWidgets('chưa được cấp quyền: chỉ xem, không có nút bật', (tester) async {
      await tester.pumpWidget(app(ZoneList.fromJson({'items': [zoneJson()], 'can_control': false})));
      await tester.pumpAndSettle();
      expect(find.text('Vùng tưới 1'), findsOneWidget);
      expect(find.text('Đang tắt'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bật'), findsNothing);
      expect(find.textContaining('chưa được cấp quyền điều khiển tưới'), findsOneWidget);
    });

    testWidgets('có quyền: bật tưới hỏi thời gian, giới hạn theo phần còn lại trong ngày', (tester) async {
      await tester.pumpWidget(app(ZoneList.fromJson({'items': [zoneJson(usedToday: 2100)], 'can_control': true})));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Bật'));
      await tester.pumpAndSettle();
      expect(find.text('Bật tưới Vùng tưới 1'), findsOneWidget);
      // Hôm nay còn 10 phút: không có lựa chọn 15 phút.
      expect(find.text('10 phút'), findsOneWidget);
      expect(find.text('15 phút'), findsNothing);
      expect(find.textContaining('tự tắt sau 10 phút'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
    });

    testWidgets('đang tưới: hiện Dừng và Dừng tất cả', (tester) async {
      await tester.pumpWidget(app(ZoneList.fromJson({'items': [zoneJson(running: true)], 'can_control': true})));
      await tester.pump();
      expect(find.textContaining('Đang tưới · còn'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Dừng'), findsOneWidget);
      expect(find.text('Dừng tất cả'), findsOneWidget);
    });

    testWidgets('công tắc tủ điện ở Tay: cảnh báo, nút bật bị khóa', (tester) async {
      final list = ZoneList.fromJson({
        'items': [zoneJson(panel: 'MANUAL', canStart: false, blocked: 'Công tắc tủ điện không ở vị trí Tự động')],
        'can_control': true,
      });
      await tester.pumpWidget(app(list, devices: [controller(panel: 'MANUAL')]));
      await tester.pumpAndSettle();
      expect(find.textContaining('công tắc tủ điện ở vị trí Tay'), findsOneWidget);
      final btn = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bật'));
      expect(btn.onPressed, isNull);
    });

    testWidgets('mất mạng: báo trạng thái cũ, không cho bật/tắt', (tester) async {
      await tester.pumpWidget(app(ZoneList.fromJson({'items': [zoneJson()], 'can_control': true}), stale: true));
      await tester.pumpAndSettle();
      expect(find.textContaining('Mất mạng'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bật'), findsNothing);
    });
  });

  group('luật tưới tự động', () {
    Map<String, dynamic> viewJson({Map<String, dynamic>? rule, String state = 'NONE'}) => {
      'rule': rule,
      'state': state,
      'stages': [
        {'code': 'POST_HARVEST', 'name': 'Phục hồi sau thu hoạch'},
        {'code': 'FLOWERING_PREPARATION', 'name': 'Chuẩn bị làm bông'},
        {'code': 'FLOWER_INDUCTION', 'name': 'Kích thích ra hoa'},
        {'code': 'FRUIT_DEVELOPMENT', 'name': 'Nuôi trái'},
      ],
      'default_stages': ['POST_HARVEST', 'FRUIT_DEVELOPMENT'],
      'current_stages': [
        {'code': 'FLOWER_INDUCTION', 'name': 'Kích thích ra hoa'},
      ],
      'usable_sensors': 1,
      'max_run_sec': 900,
    };

    test('đọc luật và tóm tắt trên vùng', () {
      final v = RuleView.fromJson(viewJson(state: 'PAUSED', rule: {
        'id': 'r1',
        'zone_id': 'z1',
        'enabled': true,
        'start_below': '25',
        'stop_above': '35',
        'run_sec': 600,
        'min_gap_sec': 3600,
        'no_rise_sec': 1200,
        'windows': [
          {'from': '05:00', 'to': '09:00'},
        ],
        'allowed_stages': ['POST_HARVEST'],
        'paused_reason': 'STAGE',
        'paused_stage': 'FLOWER_INDUCTION',
        'paused_stage_name': 'Kích thích ra hoa',
        'paused_detail': 'Vườn chuyển sang giai đoạn Kích thích ra hoa, tưới tự động tạm dừng. Bật lại khi cần.',
        'paused_at': '2026-12-16T08:00:00Z',
      }));
      expect(v.rule!.startBelow, 25);
      expect(v.rule!.windows.single.label, '05:00–09:00');
      expect(v.currentStages.single.code, 'FLOWER_INDUCTION');
      expect(ruleStateLabel(v.state), 'Tạm dừng');

      final z = IrrigationZone.fromJson(zoneJson(rule: {
        'id': 'r1',
        'state': 'ACTIVE',
        'enabled': true,
        'start_below': '25',
        'stop_above': '35',
      }));
      expect(z.rule!.state, 'ACTIVE');
      expect(z.rule!.paused, isFalse);
      expect(runEndLabel('NO_RISE'), 'Độ ẩm không tăng');
    });

    Widget form(RuleView v) => ProviderScope(
      overrides: [currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'Trang trại', role: 'OWNER'))],
      child: MaterialApp(theme: buildTheme(), home: Scaffold(body: RuleForm(zoneId: 'z1', view: v))),
    );

    testWidgets('luật mới: không gợi ý ngưỡng, mặc định bỏ giai đoạn xiết nước', (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(form(RuleView.fromJson(viewJson())));
      await tester.pumpAndSettle();
      final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].controller!.text, isEmpty);
      expect(fields[1].controller!.text, isEmpty);
      expect(fields[2].controller!.text, '10');
      FilterChip chip(String name) => tester.widget<FilterChip>(find.widgetWithText(FilterChip, name));
      expect(chip('Nuôi trái').selected, isTrue);
      expect(chip('Kích thích ra hoa').selected, isFalse);
      expect(find.textContaining('Hiện tại: Kích thích ra hoa'), findsOneWidget);
      expect(find.textContaining('đã cho phép tưới tự động trong giai đoạn'), findsNothing);

      // Hàng chip trượt ngang: cuộn tới chip trước khi bấm.
      await tester.ensureVisible(find.widgetWithText(FilterChip, 'Kích thích ra hoa'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Kích thích ra hoa'));
      await tester.pumpAndSettle();
      expect(find.textContaining('đã cho phép tưới tự động trong giai đoạn'), findsOneWidget);
    });

    testWidgets('vùng có luật tạm dừng: báo trên tab IoT', (tester) async {
      final list = ZoneList.fromJson({
        'items': [
          zoneJson(rule: {
            'id': 'r1',
            'state': 'PAUSED',
            'enabled': true,
            'start_below': '25',
            'stop_above': '35',
            'paused_reason': 'SENSOR_FAULT',
            'paused_detail': 'Đã tưới 20 phút mà độ ẩm đất không tăng.',
          }),
        ],
        'can_control': true,
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
          zonesProvider.overrideWith((ref) async => Cached(list, DateTime.now())),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: ListView(children: [IrrigationSection(orchardId: 'o1', devices: [controller()])])),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tưới tự động Vùng tưới 1 đang tạm dừng'), findsOneWidget);
      expect(find.text('Đã tưới 20 phút mà độ ẩm đất không tăng.'), findsOneWidget);
      expect(find.text('Tự động: tạm dừng'), findsOneWidget);
    });
  });
}
