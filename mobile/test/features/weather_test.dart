import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/weather/data/weather_repository.dart';
import 'package:agrifarm/features/weather/domain/weather.dart';
import 'package:agrifarm/features/weather/presentation/weather_screen.dart';
import 'package:agrifarm/features/weather/presentation/weather_widgets.dart';
import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> summary(String id, String name, {bool located = true, List<Map<String, dynamic>> adv = const []}) => {
      'orchard_id': id,
      'orchard_name': name,
      'has_location': located,
      'unavailable': false,
      'stale': false,
      if (located) 'current': {'time': '2026-12-16T09:00:00+07:00', 'kind': 'MODEL', 'temp_c': 31.4, 'code': 2},
      if (located) 'rain_prob_max_pct': 40,
      'advisories': adv,
    };

Map<String, dynamic> orchardJson({List<Map<String, dynamic>> adv = const []}) => {
      'orchard_id': 'o1',
      'orchard_name': 'Vườn A',
      'provider': 'open-meteo',
      'fetched_at': DateTime.now().toUtc().toIso8601String(),
      'stale': false,
      'current': {'time': '2026-12-16T09:00:00+07:00', 'kind': 'MODEL', 'temp_c': 30, 'humidity_pct': 78, 'code': 61},
      'hourly': [
        for (var i = 0; i < 6; i++)
          {'time': '2026-12-16T${(9 + i).toString().padLeft(2, '0')}:00:00+07:00', 'temp_c': 30, 'precip_prob_pct': i * 10, 'code': 2},
      ],
      'daily': [
        {'date': '2026-12-16', 'temp_max_c': 32, 'temp_min_c': 22, 'precip_prob_pct': 60, 'code': 61},
      ],
      'advisories': adv,
      'rule': {'enabled': true, 'rain_prob_pct': 60, 'horizon_hours': 6, 'wind_kmh': 20, 'is_default': true},
    };

void main() {
  test('đọc dự báo vườn và mã thời tiết', () {
    final w = OrchardWeather.fromJson(orchardJson(adv: [
      {'kind': 'RAIN', 'at': '2026-12-16T14:00:00+07:00', 'value': 65, 'threshold': 60, 'message': 'Khả năng mưa 65% lúc 14h.'},
    ]));
    expect(w.current!.observed, isFalse);
    expect(w.current!.humidityPct, 78);
    expect(w.hourly, hasLength(6));
    expect(w.advisories.single.icon, Icons.umbrella);
    expect(w.rule.isDefault, isTrue);
    expect(weatherCodeInfo(61).label, 'Mưa nhỏ');
    expect(weatherCodeInfo(95).label, 'Dông');
    expect(weekdayShort(DateTime(2026, 12, 20)), 'CN');
    expect(weekdayShort(DateTime(2026, 12, 21)), 'Th 2');
  });

  Widget app(Widget child, {String role = 'OWNER', List<Override> overrides = const []}) => ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: role)),
          ...overrides,
        ],
        child: MaterialApp(theme: buildTheme(), home: Scaffold(body: ListView(children: [child]))),
      );

  testWidgets('Tổng quan: mỗi vườn một dòng, vườn có gợi ý hiện cảnh báo, báo vườn thiếu GPS', (tester) async {
    final ov = WeatherOverview.fromJson({
      'enabled': true,
      'horizon_hours': 6,
      'items': [
        summary('o1', 'Vườn A'),
        summary('o2', 'Vườn B', adv: [
          {'kind': 'WIND', 'at': '2026-12-16T10:00:00+07:00', 'message': 'Gió 25 km/h lúc 10h. Cân nhắc dời lịch phun thuốc.'},
        ]),
        summary('o3', 'Vườn C', located: false),
      ],
    });
    await tester.pumpWidget(app(const FarmWeatherCard(),
        overrides: [weatherOverviewProvider.overrideWith((ref) async => Cached(ov, DateTime.now()))]));
    await tester.pumpAndSettle();
    expect(find.text('Vườn A'), findsOneWidget);
    expect(find.text(' 40%'), findsOneWidget); // dòng gọn: khả năng mưa cao nhất trong 6 giờ tới
    expect(find.text('31°'), findsNWidgets(2)); // vườn có cảnh báo vẫn hiện nhiệt độ
    expect(find.text('Gió 25 km/h lúc 10h. Cân nhắc dời lịch phun thuốc.'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text('1 vườn chưa có vị trí GPS'), findsOneWidget);
  });

  testWidgets('Tổng quan: backend tắt thời tiết thì ẩn khối', (tester) async {
    final ov = WeatherOverview.fromJson({'enabled': false, 'items': [summary('o1', 'Vườn A')]});
    await tester.pumpWidget(app(const FarmWeatherCard(),
        overrides: [weatherOverviewProvider.overrideWith((ref) async => Cached(ov, DateTime.now()))]));
    await tester.pumpAndSettle();
    expect(find.text('Thời tiết'), findsNothing);
  });

  testWidgets('vườn chưa có GPS: chủ vườn thấy lối thêm vị trí, nhân công không thấy', (tester) async {
    await tester.pumpWidget(app(const OrchardWeatherCard(orchardId: 'o1', hasLocation: false)));
    expect(find.text('Thêm vị trí GPS của vườn'), findsOneWidget);
    await tester.pumpWidget(app(const OrchardWeatherCard(orchardId: 'o1', hasLocation: false), role: 'WORKER'));
    expect(find.text('Thêm vị trí GPS của vườn'), findsNothing);
  });

  testWidgets('khối thời tiết vườn: nhiệt độ, khả năng mưa và gợi ý', (tester) async {
    final w = OrchardWeather.fromJson(orchardJson(adv: [
      {'kind': 'RAIN', 'at': '2026-12-16T14:00:00+07:00', 'message': 'Khả năng mưa 65% lúc 14h. Cân nhắc dời lịch phun thuốc.'},
    ]));
    await tester.pumpWidget(app(const OrchardWeatherCard(orchardId: 'o1'),
        overrides: [orchardWeatherProvider('o1').overrideWith((ref) async => Cached(w, DateTime.now(), stale: true))]));
    await tester.pumpAndSettle();
    expect(find.text('30°C · Mưa nhỏ'), findsOneWidget);
    expect(find.text('Độ ẩm 78% · Mưa 50% trong 6 giờ tới'), findsOneWidget);
    expect(find.text('Khả năng mưa 65% lúc 14h. Cân nhắc dời lịch phun thuốc.'), findsOneWidget);
    expect(find.textContaining('Bản dự báo cũ'), findsOneWidget);
  });

  testWidgets('màn Thời tiết: hiện tại ghi rõ là ước tính, dự báo 7 ngày, xem theo giờ, nguồn dữ liệu', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    const orchard = Orchard(
      id: 'o1',
      farmId: 'f1',
      name: 'Vườn A',
      status: 'ACTIVE',
      displayStatus: OrchardDisplayStatus.active,
      syncState: SyncState.synced,
      latitude: '12.68',
      longitude: '108.04',
    );
    final w = OrchardWeather.fromJson(orchardJson());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'Trang trại', role: 'WORKER')),
        orchardsProvider.overrideWith((ref) => Stream.value(const [orchard])),
        orchardWeatherProvider('o1').overrideWith((ref) async => Cached(w, DateTime.now())),
      ],
      child: MaterialApp(theme: buildTheme(), home: const WeatherScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Vườn A'), findsOneWidget);
    expect(find.text('30°C'), findsOneWidget);
    expect(find.textContaining('không phải trạm đo'), findsOneWidget);
    expect(find.byIcon(Icons.tune), findsNothing); // nhân công không chỉnh ngưỡng
    expect(find.textContaining('Nguồn: Open-Meteo'), findsOneWidget);
    // Dự báo 7 ngày hiện ngay dưới thẻ hiện tại (mockup); "Xem theo giờ" đổi sang danh sách từng giờ.
    expect(find.text('32° / 22°'), findsOneWidget);
    await tester.tap(find.text('Xem theo giờ'));
    await tester.pumpAndSettle();
    expect(find.text('32° / 22°'), findsNothing);
    expect(find.text('Dự báo 7 ngày'), findsOneWidget);
  });
}
