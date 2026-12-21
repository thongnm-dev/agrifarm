import 'package:material_ui/material_ui.dart';

/// Dự báo thời tiết theo vườn do backend chuẩn hóa (ADR-013). Mã thời tiết theo chuẩn WMO.

double? _d(Object? v) => (v as num?)?.toDouble();
DateTime _t(Object? v) => DateTime.parse(v as String).toLocal();

class WeatherNow {
  const WeatherNow({
    required this.time,
    required this.observed,
    required this.tempC,
    required this.code,
    this.humidityPct,
    this.precipMm,
    this.windKmh,
    this.uvIndex,
  });

  factory WeatherNow.fromJson(Map<String, dynamic> j) => WeatherNow(
        time: _t(j['time']),
        observed: j['kind'] == 'OBSERVED',
        tempC: _d(j['temp_c'])!,
        code: (j['code'] as num?)?.toInt() ?? 0,
        humidityPct: _d(j['humidity_pct']),
        precipMm: _d(j['precip_mm']),
        windKmh: _d(j['wind_kmh']),
        uvIndex: _d(j['uv_index']),
      );

  final DateTime time;

  /// true = số đo của trạm; false = mô hình ước tính cho đúng tọa độ vườn.
  final bool observed;
  final double tempC;
  final int code;
  final double? humidityPct;
  final double? precipMm;
  final double? windKmh;
  final double? uvIndex;
}

class WeatherHour {
  const WeatherHour({required this.time, required this.tempC, required this.code, this.precipProbPct, this.precipMm, this.windKmh});

  factory WeatherHour.fromJson(Map<String, dynamic> j) => WeatherHour(
        time: _t(j['time']),
        tempC: _d(j['temp_c'])!,
        code: (j['code'] as num?)?.toInt() ?? 0,
        precipProbPct: _d(j['precip_prob_pct']),
        precipMm: _d(j['precip_mm']),
        windKmh: _d(j['wind_kmh']),
      );

  final DateTime time;
  final double tempC;
  final int code;
  final double? precipProbPct;
  final double? precipMm;
  final double? windKmh;
}

class WeatherDay {
  const WeatherDay({
    required this.date,
    required this.maxC,
    required this.minC,
    required this.code,
    this.precipProbPct,
    this.precipMm,
    this.windMaxKmh,
    this.uvMax,
  });

  factory WeatherDay.fromJson(Map<String, dynamic> j) => WeatherDay(
        date: DateTime.parse(j['date'] as String),
        maxC: _d(j['temp_max_c'])!,
        minC: _d(j['temp_min_c'])!,
        code: (j['code'] as num?)?.toInt() ?? 0,
        precipProbPct: _d(j['precip_prob_pct']),
        precipMm: _d(j['precip_mm']),
        windMaxKmh: _d(j['wind_max_kmh']),
        uvMax: _d(j['uv_index_max']),
      );

  final DateTime date;
  final double maxC;
  final double minC;
  final int code;
  final double? precipProbPct;
  final double? precipMm;
  final double? windMaxKmh;
  final double? uvMax;
}

/// Gợi ý theo thời tiết (mưa, gió). Chỉ là gợi ý, không phải khuyến cáo nông học.
class WeatherAdvisory {
  const WeatherAdvisory({required this.kind, required this.at, required this.message});

  factory WeatherAdvisory.fromJson(Map<String, dynamic> j) =>
      WeatherAdvisory(kind: j['kind'] as String, at: _t(j['at']), message: j['message'] as String);

  final String kind; // RAIN | WIND
  final DateTime at;
  final String message;

  IconData get icon => kind == 'WIND' ? Icons.air : Icons.umbrella;
}

class AdvisoryRule {
  const AdvisoryRule({
    required this.enabled,
    required this.rainProbPct,
    required this.horizonHours,
    required this.windKmh,
    this.isDefault = false,
  });

  factory AdvisoryRule.fromJson(Map<String, dynamic> j) => AdvisoryRule(
        enabled: j['enabled'] as bool,
        rainProbPct: (j['rain_prob_pct'] as num).toInt(),
        horizonHours: (j['horizon_hours'] as num).toInt(),
        windKmh: _d(j['wind_kmh'])!,
        isDefault: j['is_default'] as bool? ?? false,
      );

  final bool enabled;
  final int rainProbPct;
  final int horizonHours;
  final double windKmh;
  final bool isDefault;

  Map<String, dynamic> toJson() =>
      {'enabled': enabled, 'rain_prob_pct': rainProbPct, 'horizon_hours': horizonHours, 'wind_kmh': windKmh};
}

/// Dữ liệu màn Thời tiết (WF-15) của một vườn.
class OrchardWeather {
  const OrchardWeather({
    required this.orchardId,
    required this.orchardName,
    required this.provider,
    required this.fetchedAt,
    required this.stale,
    required this.hourly,
    required this.daily,
    required this.advisories,
    required this.rule,
    this.address,
    this.current,
  });

  factory OrchardWeather.fromJson(Map<String, dynamic> j) => OrchardWeather(
        orchardId: j['orchard_id'] as String,
        orchardName: j['orchard_name'] as String,
        address: j['address'] as String?,
        provider: j['provider'] as String,
        fetchedAt: _t(j['fetched_at']),
        stale: j['stale'] as bool? ?? false,
        current: j['current'] == null ? null : WeatherNow.fromJson(j['current'] as Map<String, dynamic>),
        hourly: [for (final h in (j['hourly'] as List? ?? const [])) WeatherHour.fromJson(h as Map<String, dynamic>)],
        daily: [for (final d in (j['daily'] as List? ?? const [])) WeatherDay.fromJson(d as Map<String, dynamic>)],
        advisories: [
          for (final a in (j['advisories'] as List? ?? const [])) WeatherAdvisory.fromJson(a as Map<String, dynamic>),
        ],
        rule: AdvisoryRule.fromJson(j['rule'] as Map<String, dynamic>),
      );

  final String orchardId;
  final String orchardName;
  final String? address;
  final String provider;
  final DateTime fetchedAt;

  /// true = nhà cung cấp đang lỗi, server trả bản dự báo cũ.
  final bool stale;
  final WeatherNow? current;
  final List<WeatherHour> hourly;
  final List<WeatherDay> daily;
  final List<WeatherAdvisory> advisories;
  final AdvisoryRule rule;
}

/// Một dòng tóm tắt thời tiết của vườn trên Tổng quan.
class WeatherSummary {
  const WeatherSummary({
    required this.orchardId,
    required this.orchardName,
    required this.hasLocation,
    required this.unavailable,
    required this.stale,
    required this.advisories,
    this.current,
    this.today,
    this.rainProbMaxPct,
  });

  factory WeatherSummary.fromJson(Map<String, dynamic> j) => WeatherSummary(
        orchardId: j['orchard_id'] as String,
        orchardName: j['orchard_name'] as String,
        hasLocation: j['has_location'] as bool? ?? false,
        unavailable: j['unavailable'] as bool? ?? false,
        stale: j['stale'] as bool? ?? false,
        current: j['current'] == null ? null : WeatherNow.fromJson(j['current'] as Map<String, dynamic>),
        today: j['today'] == null ? null : WeatherDay.fromJson(j['today'] as Map<String, dynamic>),
        rainProbMaxPct: _d(j['rain_prob_max_pct']),
        advisories: [
          for (final a in (j['advisories'] as List? ?? const [])) WeatherAdvisory.fromJson(a as Map<String, dynamic>),
        ],
      );

  final String orchardId;
  final String orchardName;
  final bool hasLocation;
  final bool unavailable;
  final bool stale;
  final WeatherNow? current;
  final WeatherDay? today;
  final double? rainProbMaxPct;
  final List<WeatherAdvisory> advisories;
}

class WeatherOverview {
  const WeatherOverview({required this.items, required this.horizonHours, required this.enabled});

  factory WeatherOverview.fromJson(Map<String, dynamic> j) => WeatherOverview(
        items: [for (final i in (j['items'] as List? ?? const [])) WeatherSummary.fromJson(i as Map<String, dynamic>)],
        horizonHours: (j['horizon_hours'] as num?)?.toInt() ?? 6,
        enabled: j['enabled'] as bool? ?? true,
      );

  final List<WeatherSummary> items;
  final int horizonHours;
  final bool enabled;
}

/// Mô tả tiếng Việt và biểu tượng cho mã thời tiết WMO.
({String label, IconData icon}) weatherCodeInfo(int code) => switch (code) {
      0 => (label: 'Trời quang', icon: Icons.wb_sunny),
      1 => (label: 'Ít mây', icon: Icons.wb_sunny),
      2 => (label: 'Có mây', icon: Icons.wb_cloudy_outlined),
      3 => (label: 'Nhiều mây', icon: Icons.cloud_outlined),
      45 || 48 => (label: 'Sương mù', icon: Icons.foggy),
      51 || 53 || 55 || 56 || 57 => (label: 'Mưa phùn', icon: Icons.grain),
      61 || 66 || 80 => (label: 'Mưa nhỏ', icon: Icons.umbrella_outlined),
      63 || 81 => (label: 'Mưa vừa', icon: Icons.umbrella),
      65 || 67 || 82 => (label: 'Mưa to', icon: Icons.umbrella),
      71 || 73 || 75 || 77 || 85 || 86 => (label: 'Tuyết', icon: Icons.ac_unit),
      95 => (label: 'Dông', icon: Icons.thunderstorm_outlined),
      96 || 99 => (label: 'Dông kèm mưa đá', icon: Icons.thunderstorm),
      _ => (label: 'Không rõ', icon: Icons.help_outline),
    };

/// Màu biểu tượng thời tiết như mockup: nắng vàng, mây xám xanh, mưa xanh dương, dông tím.
Color weatherIconColor(int code) => switch (code) {
      0 || 1 => const Color(0xFFF5A623),
      2 || 3 || 45 || 48 => const Color(0xFF7C93A6),
      95 || 96 || 99 => const Color(0xFF6A5ACD),
      71 || 73 || 75 || 77 || 85 || 86 => const Color(0xFF90A4AE),
      _ => const Color(0xFF3D8BD9),
    };

/// "Th 2", "CN"...
String weekdayShort(DateTime d) => d.weekday == DateTime.sunday ? 'CN' : 'Th ${d.weekday + 1}';

String formatTemp(double c) => '${c.round()}°';

/// Một gợi ý thời tiết gộp cho nhiều vườn cùng loại (gió hoặc mưa). Các vườn gần nhau thường
/// cho cùng một cảnh báo, nên màn Thông báo hiện một dòng thay vì lặp lại từng vườn.
class AdvisoryGroup {
  const AdvisoryGroup({required this.kind, required this.first, required this.orchards});

  final String kind;
  /// Gợi ý sớm nhất trong nhóm, dùng làm nội dung chính.
  final WeatherAdvisory first;
  /// (id, tên) các vườn có gợi ý loại này, theo thứ tự của danh sách gốc.
  final List<(String, String)> orchards;

  IconData get icon => first.icon;

  String get title {
    final what = kind == 'WIND' ? 'Gió mạnh' : 'Có thể mưa';
    return orchards.length == 1 ? '$what · ${orchards.single.$2}' : '$what · ${orchards.length} vườn';
  }
}

List<AdvisoryGroup> groupAdvisories(List<WeatherSummary> items) {
  final advisories = <String, List<WeatherAdvisory>>{};
  final orchards = <String, Map<String, String>>{};
  for (final w in items) {
    for (final a in w.advisories) {
      advisories.putIfAbsent(a.kind, () => []).add(a);
      orchards.putIfAbsent(a.kind, () => {})[w.orchardId] = w.orchardName;
    }
  }
  return [
    for (final kind in advisories.keys)
      AdvisoryGroup(
        kind: kind,
        first: (advisories[kind]!..sort((a, b) => a.at.compareTo(b.at))).first,
        orchards: [for (final e in orchards[kind]!.entries) (e.key, e.value)],
      ),
  ];
}
