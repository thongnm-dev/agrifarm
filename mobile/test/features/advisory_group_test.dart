import 'package:agrifarm/features/weather/domain/weather.dart';
import 'package:flutter_test/flutter_test.dart';

WeatherSummary _w(String id, String name, List<Map<String, dynamic>> adv) =>
    WeatherSummary.fromJson({'orchard_id': id, 'orchard_name': name, 'advisories': adv});

void main() {
  test('gợi ý cùng loại của nhiều vườn gộp thành một dòng', () {
    final wind20 = {'kind': 'WIND', 'at': '2026-12-19T13:00:00Z', 'message': 'Gió 20 km/h lúc 20h.'};
    final wind21 = {'kind': 'WIND', 'at': '2026-12-19T14:00:00Z', 'message': 'Gió 20 km/h lúc 21h.'};
    final rain = {'kind': 'RAIN', 'at': '2026-12-19T15:00:00Z', 'message': 'Khả năng mưa 70%.'};
    final groups = groupAdvisories([
      _w('a', 'Vườn A', [wind21]),
      _w('b', 'Vườn B', [wind20, rain]),
      _w('c', 'Vườn C', []),
    ]);
    expect(groups, hasLength(2));
    final wind = groups.firstWhere((g) => g.kind == 'WIND');
    expect(wind.title, 'Gió mạnh · 2 vườn');
    expect(wind.first.message, 'Gió 20 km/h lúc 20h.');
    expect(wind.orchards.map((o) => o.$2), ['Vườn A', 'Vườn B']);
    expect(groups.firstWhere((g) => g.kind == 'RAIN').title, 'Có thể mưa · Vườn B');
  });
}
