import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/iot/data/iot_repository.dart';
import 'package:agrifarm/features/iot/data/irrigation_repository.dart';
import 'package:agrifarm/features/iot/domain/iot.dart';
import 'package:agrifarm/features/iot/presentation/iot_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Phản hồi /iot/overview giống server (số thập phân dạng chuỗi).
Map<String, dynamic> overviewJson({bool online = true}) => {
  'server_time': '2026-12-16T06:44:00Z',
  'devices_online': online ? 1 : 0,
  'devices_offline': online ? 0 : 1,
  'devices': [
    {
      'id': 'd1',
      'serial': 'AF-BMCYAWUN',
      'kind': 'CONTROLLER',
      'name': 'Tủ vườn A',
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'block_id': null,
      'block_name': null,
      'firmware': '0.1.0',
      'sample_sec': 300,
      'online': online,
      'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      'claimed_at': '2026-12-16T06:40:00Z',
      'sensor_count': 3,
    },
  ],
  'orchards': [
    {
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'soil_moisture': '23.9',
      'moisture_at': DateTime.now().toUtc().toIso8601String(),
      'level': 'LOW',
      'air_temp': '31.5',
      'air_humidity': null,
      'rain_today': '1.2',
      'stale': false,
      'open_alerts': 1,
    },
  ],
  'sensors': [
    {
      'id': 's1',
      'device_id': 'd1',
      'device_name': 'Tủ vườn A',
      'channel': 'soil1',
      'type': 'SOIL_MOISTURE',
      'unit': '%',
      'name': 'Đầu dò gốc 1',
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'own_location': false,
      'calibration': {'raw_dry': '3000', 'vwc_dry': '5', 'raw_wet': '1300', 'vwc_wet': '45'},
      'calibration_version': 1,
      'threshold_low': '25',
      'threshold_high': '60',
      'stale_after_sec': 900,
      'last_raw': '2400',
      'last_value': '19.1',
      'last_reading_at': DateTime.now().toUtc().toIso8601String(),
      'stale': false,
      'level': 'LOW',
    },
    {
      'id': 's2',
      'device_id': 'd1',
      'device_name': 'Tủ vườn A',
      'channel': 'soil2',
      'type': 'SOIL_MOISTURE',
      'unit': '%',
      'name': 'Độ ẩm đất (soil2)',
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'own_location': false,
      'calibration': null,
      'calibration_version': 0,
      'threshold_low': null,
      'threshold_high': null,
      'stale_after_sec': 900,
      'last_raw': '2310',
      'last_value': null,
      'last_reading_at': DateTime.now().toUtc().toIso8601String(),
      'stale': false,
      'level': 'UNKNOWN',
    },
    {
      'id': 's3',
      'device_id': 'd1',
      'device_name': 'Tủ vườn A',
      'channel': 'air_t',
      'type': 'AIR_TEMP',
      'unit': '°C',
      'name': 'Nhiệt độ không khí (air_t)',
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'own_location': false,
      'calibration': null,
      'calibration_version': 0,
      'threshold_low': null,
      'threshold_high': null,
      'stale_after_sec': 900,
      'last_raw': '31.5',
      'last_value': '31.5',
      'last_reading_at': '2026-12-15T06:44:00Z',
      'stale': true,
      'level': 'UNKNOWN',
    },
  ],
  'alerts': [
    {
      'id': 'a1',
      'sensor_id': 's1',
      'sensor_name': 'Đầu dò gốc 1',
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'kind': 'LOW',
      'threshold': '25',
      'last_value': '19.1',
      'unit': '%',
      'opened_at': '2026-12-16T06:30:00Z',
    },
  ],
};

void main() {
  group('domain', () {
    test('đọc overview từ server', () {
      final ov = IotOverview.fromJson(overviewJson());
      expect(ov.devicesOnline, 1);
      expect(ov.devices.single.location, 'Vườn A');
      final o = ov.orchard('o1')!;
      expect(o.soilMoisture, 23.9);
      expect(o.level, SensorLevel.low);
      expect(o.airHumidity, isNull);
      final s1 = ov.sensors[0];
      expect(s1.valueLabel, '19,1%');
      expect(s1.thresholdLabel, 'Ngưỡng 25–60%');
      expect(s1.uncalibrated, isFalse);
      final s2 = ov.sensors[1];
      expect(s2.uncalibrated, isTrue);
      expect(s2.valueLabel, 'Thô 2.310');
      expect(ov.sensors[2].stale, isTrue);
      expect(ov.alerts.single.message, 'Đầu dò gốc 1 thấp: 19,1% (dưới 25%)');
    });

    test('định dạng số và thời gian', () {
      expect(formatSensorNumber(2310), '2.310');
      expect(formatSensorNumber(31.54), '31,5');
      expect(formatSensorNumber(-1.25), '-1,3');
      expect(formatSensorNumber(1234567.8), '1.234.567,8');
      final now = DateTime(2026, 12, 16, 12);
      expect(timeAgo(null), 'chưa có số đo');
      expect(timeAgo(now.subtract(const Duration(seconds: 20)), now: now), 'vừa xong');
      expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5 phút trước');
      expect(timeAgo(now.subtract(const Duration(hours: 2)), now: now), '2 giờ trước');
      expect(timeAgo(now.subtract(const Duration(days: 3)), now: now), '3 ngày trước');
    });
  });

  group('màn IoT', () {
    Widget app(Cached<IotOverview>? data, {String role = 'OWNER'}) => ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: role)),
        iotOverviewProvider.overrideWith((ref) async => data),
        sensorHistoryProvider.overrideWith((ref, k) async => null),
        zonesProvider.overrideWith((ref) async => null),
        iotLiveProvider.overrideWith((ref) {}),
      ],
      child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: IotScreen())),
    );

    testWidgets('chưa có thiết bị: hiện "Kết nối thiết bị"; chỉ chủ trang trại thấy nút thêm', (tester) async {
      final empty = Cached(IotOverview.fromJson({'devices': [], 'orchards': [], 'sensors': [], 'alerts': []}), DateTime.now());
      await tester.pumpWidget(app(empty));
      await tester.pumpAndSettle();
      expect(find.text('Kết nối thiết bị'), findsOneWidget);
      expect(find.text('Thêm thiết bị'), findsOneWidget);

      await tester.pumpWidget(app(empty, role: 'WORKER'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm thiết bị'), findsNothing);
    });

    testWidgets('giám sát: độ ẩm, cảnh báo, số đo cũ', (tester) async {
      await tester.pumpWidget(app(Cached(IotOverview.fromJson(overviewJson()), DateTime.now())));
      await tester.pumpAndSettle();
      expect(find.text('23,9%'), findsOneWidget);
      expect(find.text('31,5°C'), findsWidgets);
      expect(find.text('1,2 mm'), findsOneWidget);
      expect(find.text('Đầu dò gốc 1 thấp: 19,1% (dưới 25%)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Thô 2.310'), 200);
      expect(find.textContaining('Chưa hiệu chuẩn'), findsOneWidget);
    });

    testWidgets('mất mạng: báo đang dùng số liệu đã tải', (tester) async {
      await tester.pumpWidget(app(Cached(IotOverview.fromJson(overviewJson(online: false)), DateTime.now(), stale: true)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đang mất mạng'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Thiết bị mất kết nối'), 200);
      await tester.scrollUntilVisible(find.textContaining('không dùng để tưới'), 200);
      expect(find.textContaining('không dùng để tưới'), findsOneWidget);
    });

    testWidgets('chưa từng tải được và đang mất mạng', (tester) async {
      await tester.pumpWidget(app(null));
      await tester.pumpAndSettle();
      expect(find.text('Chưa tải được dữ liệu cảm biến'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });
}
