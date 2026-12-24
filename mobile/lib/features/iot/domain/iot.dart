/// Dữ liệu giám sát IoT (WF-13). Chỉ online (ADR-016): app giữ bản tải gần nhất để xem khi mất mạng.
library;

double? _num(Object? v) => v == null ? null : double.tryParse(v.toString());
DateTime? _time(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

abstract final class SensorType {
  static const soilMoisture = 'SOIL_MOISTURE';
  static const soilTemp = 'SOIL_TEMP';
  static const airTemp = 'AIR_TEMP';
  static const airHumidity = 'AIR_HUMIDITY';
  static const rain = 'RAIN';
}

/// Tên đầu nối cho người dùng: "pump1" → "Bơm 1", "soil2" → "Cảm biến đất 2".
/// Mã gốc chỉ hiện ở chi tiết thiết bị, cho người lắp đặt đối chiếu với tủ. Mã lạ giữ nguyên.
String channelLabel(String channel) {
  final m = RegExp(r'^([a-z_]+?)_?(\d*)$').firstMatch(channel);
  final name = switch (m?.group(1)) {
    'pump' => 'Bơm',
    'valve' => 'Van',
    'soil' => 'Cảm biến đất',
    'soil_t' => 'Nhiệt độ đất',
    'air_t' => 'Nhiệt độ không khí',
    'air_h' => 'Độ ẩm không khí',
    'rain' => 'Đo mưa',
    'flow' => 'Đo lưu lượng',
    _ => null,
  };
  if (name == null) return channel;
  final n = m!.group(2)!;
  return n.isEmpty ? name : '$name $n';
}

/// Mức so với ngưỡng của chủ vườn. App không gợi ý ngưỡng tưới (ADR-009 quy tắc 1).
enum SensorLevel {
  low('Thấp'),
  normal('Bình thường'),
  high('Cao'),
  unknown('Chưa đặt ngưỡng');

  const SensorLevel(this.label);
  final String label;

  static SensorLevel parse(Object? v) => switch (v) {
    'LOW' => low,
    'NORMAL' => normal,
    'HIGH' => high,
    _ => unknown,
  };
}

class IotDevice {
  const IotDevice({
    required this.id,
    required this.serial,
    required this.name,
    required this.online,
    required this.sampleSec,
    required this.sensorCount,
    this.orchardId,
    this.orchardName,
    this.blockId,
    this.blockName,
    this.firmware,
    this.lastSeenAt,
    this.panelMode,
    this.estop,
    this.outputs = const [],
  });

  factory IotDevice.fromJson(Map<String, dynamic> j) => IotDevice(
    id: j['id'] as String,
    serial: j['serial'] as String,
    name: j['name'] as String? ?? j['serial'] as String,
    online: j['online'] == true,
    sampleSec: (j['sample_sec'] as num?)?.toInt() ?? 300,
    sensorCount: (j['sensor_count'] as num?)?.toInt() ?? 0,
    orchardId: j['orchard_id'] as String?,
    orchardName: j['orchard_name'] as String?,
    blockId: j['block_id'] as String?,
    blockName: j['block_name'] as String?,
    firmware: j['firmware'] as String?,
    lastSeenAt: _time(j['last_seen_at']),
    panelMode: j['panel_mode'] as String?,
    estop: j['estop'] as bool?,
    outputs: [
      for (final o in (j['outputs'] as List? ?? const []).cast<Map<String, dynamic>>())
        DeviceOutput(channel: o['ch'] as String, type: o['type'] as String, on: o['on'] as bool?),
    ],
  );

  final String id;
  final String serial;
  final String name;
  final bool online;
  final int sampleSec;
  final int sensorCount;
  final String? orchardId;
  final String? orchardName;
  final String? blockId;
  final String? blockName;
  final String? firmware;
  final DateTime? lastSeenAt;

  /// Công tắc tủ điện MANUAL/OFF/AUTO do bộ điều khiển báo; null với thiết bị chỉ đo.
  final String? panelMode;
  final bool? estop;
  final List<DeviceOutput> outputs;

  bool get isController => outputs.isNotEmpty;

  String get location => [orchardName, blockName].whereType<String>().join(' · ');
}

/// Đầu ra bơm/van của bộ điều khiển. [on] null khi chưa có trạng thái.
class DeviceOutput {
  const DeviceOutput({required this.channel, required this.type, this.on});
  final String channel;
  final String type;
  final bool? on;

  bool get isPump => type == 'PUMP';
  bool get isValve => type == 'VALVE';
}

class SensorCalibration {
  const SensorCalibration({required this.rawDry, required this.vwcDry, required this.rawWet, required this.vwcWet});

  static SensorCalibration? fromJson(Object? v) {
    if (v is! Map) return null;
    return SensorCalibration(
      rawDry: _num(v['raw_dry']) ?? 0,
      vwcDry: _num(v['vwc_dry']) ?? 0,
      rawWet: _num(v['raw_wet']) ?? 0,
      vwcWet: _num(v['vwc_wet']) ?? 0,
    );
  }

  final double rawDry;
  final double vwcDry;
  final double rawWet;
  final double vwcWet;
}

class IotSensor {
  const IotSensor({
    required this.id,
    required this.deviceId,
    required this.deviceName,
    required this.channel,
    required this.type,
    required this.unit,
    required this.name,
    required this.stale,
    required this.level,
    required this.staleAfterSec,
    required this.calibrationVersion,
    required this.ownLocation,
    this.orchardId,
    this.orchardName,
    this.blockId,
    this.blockName,
    this.calibration,
    this.thresholdLow,
    this.thresholdHigh,
    this.lastRaw,
    this.lastValue,
    this.lastReadingAt,
  });

  factory IotSensor.fromJson(Map<String, dynamic> j) => IotSensor(
    id: j['id'] as String,
    deviceId: j['device_id'] as String,
    deviceName: j['device_name'] as String? ?? '',
    channel: j['channel'] as String,
    type: j['type'] as String,
    unit: j['unit'] as String? ?? '',
    name: j['name'] as String? ?? channelLabel(j['channel'] as String),
    stale: j['stale'] != false,
    level: SensorLevel.parse(j['level']),
    staleAfterSec: (j['stale_after_sec'] as num?)?.toInt() ?? 900,
    calibrationVersion: (j['calibration_version'] as num?)?.toInt() ?? 0,
    ownLocation: j['own_location'] == true,
    orchardId: j['orchard_id'] as String?,
    orchardName: j['orchard_name'] as String?,
    blockId: j['block_id'] as String?,
    blockName: j['block_name'] as String?,
    calibration: SensorCalibration.fromJson(j['calibration']),
    thresholdLow: _num(j['threshold_low']),
    thresholdHigh: _num(j['threshold_high']),
    lastRaw: _num(j['last_raw']),
    lastValue: _num(j['last_value']),
    lastReadingAt: _time(j['last_reading_at']),
  );

  final String id;
  final String deviceId;
  final String deviceName;
  final String channel;
  final String type;
  final String unit;
  final String name;
  final bool stale;
  final SensorLevel level;
  final int staleAfterSec;
  final int calibrationVersion;
  final bool ownLocation;
  final String? orchardId;
  final String? orchardName;
  final String? blockId;
  final String? blockName;
  final SensorCalibration? calibration;
  final double? thresholdLow;
  final double? thresholdHigh;
  final double? lastRaw;
  final double? lastValue;
  final DateTime? lastReadingAt;

  bool get isSoil => type == SensorType.soilMoisture;

  /// Cảm biến độ ẩm đất chưa hiệu chuẩn: chỉ có giá trị thô, không có VWC %.
  bool get uncalibrated => isSoil && calibration == null;

  String get thresholdLabel {
    if (thresholdLow == null && thresholdHigh == null) return 'Chưa đặt ngưỡng';
    final lo = thresholdLow == null ? '—' : formatSensorNumber(thresholdLow!);
    final hi = thresholdHigh == null ? '—' : formatSensorNumber(thresholdHigh!);
    return 'Ngưỡng $lo–$hi$unit';
  }

  /// "28%", "31,5°C", "Thô 2.310" (chưa hiệu chuẩn) hoặc "—".
  String get valueLabel {
    if (lastValue != null) return '${formatSensorNumber(lastValue!)}${unit == 'mm' ? '\u00A0mm' : unit}';
    if (lastRaw != null) return 'Thô ${formatSensorNumber(lastRaw!)}';
    return '—';
  }
}

class IotAlert {
  const IotAlert({
    required this.id,
    required this.sensorId,
    required this.sensorName,
    required this.kind,
    required this.threshold,
    required this.lastValue,
    required this.unit,
    required this.openedAt,
    this.orchardId,
    this.orchardName,
  });

  factory IotAlert.fromJson(Map<String, dynamic> j) => IotAlert(
    id: j['id'] as String,
    sensorId: j['sensor_id'] as String,
    sensorName: j['sensor_name'] as String? ?? '',
    kind: j['kind'] as String,
    threshold: _num(j['threshold']) ?? 0,
    lastValue: _num(j['last_value']) ?? 0,
    unit: j['unit'] as String? ?? '',
    openedAt: _time(j['opened_at']) ?? DateTime.now(),
    orchardId: j['orchard_id'] as String?,
    orchardName: j['orchard_name'] as String?,
  );

  final String id;
  final String sensorId;
  final String sensorName;
  final String kind;
  final double threshold;
  final double lastValue;
  final String unit;
  final DateTime openedAt;
  final String? orchardId;
  final String? orchardName;

  String get message {
    final v = '${formatSensorNumber(lastValue)}$unit';
    final t = '${formatSensorNumber(threshold)}$unit';
    return kind == 'LOW' ? '$sensorName thấp: $v (dưới $t)' : '$sensorName cao: $v (trên $t)';
  }
}

/// Số đo tổng hợp của một vườn: trung vị độ ẩm các đầu dò còn mới (ADR-009 quy tắc 3).
class OrchardIot {
  const OrchardIot({
    required this.orchardId,
    required this.orchardName,
    required this.level,
    required this.stale,
    required this.openAlerts,
    this.probeCount = 0,
    this.levelCount = 0,
    this.soilMoisture,
    this.moistureAt,
    this.airTemp,
    this.airHumidity,
    this.rainToday,
  });

  factory OrchardIot.fromJson(Map<String, dynamic> j) => OrchardIot(
    orchardId: j['orchard_id'] as String,
    orchardName: j['orchard_name'] as String? ?? '',
    level: SensorLevel.parse(j['level']),
    stale: j['stale'] == true,
    openAlerts: (j['open_alerts'] as num?)?.toInt() ?? 0,
    probeCount: (j['probe_count'] as num?)?.toInt() ?? 0,
    levelCount: (j['level_count'] as num?)?.toInt() ?? 0,
    soilMoisture: _num(j['soil_moisture']),
    moistureAt: _time(j['moisture_at']),
    airTemp: _num(j['air_temp']),
    airHumidity: _num(j['air_humidity']),
    rainToday: _num(j['rain_today']),
  );

  final String orchardId;
  final String orchardName;
  final SensorLevel level;
  final bool stale;
  final int openAlerts;

  /// Số đầu dò độ ẩm còn mới, và số đầu dò đang ở mức [level] (mức xấu nhất).
  final int probeCount;
  final int levelCount;
  final double? soilMoisture;
  final DateTime? moistureAt;

  /// Nhãn mức: số giữa là trung vị nên có thể nằm trong ngưỡng trong khi một đầu dò thấp;
  /// khi chỉ một phần đầu dò lệch ngưỡng thì ghi rõ "1/2 điểm thấp".
  String get levelLabel {
    final partial = probeCount > 1 && levelCount > 0 && levelCount < probeCount;
    if (!partial || (level != SensorLevel.low && level != SensorLevel.high)) return level.label;
    return '$levelCount/$probeCount điểm ${level.label.toLowerCase()}';
  }
  final double? airTemp;
  final double? airHumidity;
  final double? rainToday;
}

class IotOverview {
  const IotOverview({
    required this.devicesOnline,
    required this.devicesOffline,
    required this.devices,
    required this.orchards,
    required this.sensors,
    required this.alerts,
  });

  factory IotOverview.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) => (j[k] as List? ?? const []).cast<Map<String, dynamic>>();
    return IotOverview(
      devicesOnline: (j['devices_online'] as num?)?.toInt() ?? 0,
      devicesOffline: (j['devices_offline'] as num?)?.toInt() ?? 0,
      devices: [for (final d in list('devices')) IotDevice.fromJson(d)],
      orchards: [for (final o in list('orchards')) OrchardIot.fromJson(o)],
      sensors: [for (final s in list('sensors')) IotSensor.fromJson(s)],
      alerts: [for (final a in list('alerts')) IotAlert.fromJson(a)],
    );
  }

  final int devicesOnline;
  final int devicesOffline;
  final List<IotDevice> devices;
  final List<OrchardIot> orchards;
  final List<IotSensor> sensors;
  final List<IotAlert> alerts;

  OrchardIot? orchard(String id) {
    for (final o in orchards) {
      if (o.orchardId == id) return o;
    }
    return null;
  }
}

class ReadingPoint {
  const ReadingPoint(this.t, this.avg, this.min, this.max);
  final DateTime t;
  final double avg;
  final double min;
  final double max;
}

class SensorHistory {
  const SensorHistory({required this.sensor, required this.period, required this.usesRaw, required this.points});

  factory SensorHistory.fromJson(Map<String, dynamic> j) => SensorHistory(
    sensor: IotSensor.fromJson(j['sensor'] as Map<String, dynamic>),
    period: j['period'] as String? ?? '1d',
    usesRaw: j['uses_raw'] == true,
    points: [
      for (final p in (j['points'] as List? ?? const []).cast<Map<String, dynamic>>())
        ReadingPoint(_time(p['t'])!, _num(p['avg'])!, _num(p['min'])!, _num(p['max'])!),
    ],
  );

  final IotSensor sensor;
  final String period;
  final bool usesRaw;
  final List<ReadingPoint> points;
}

/// Số kiểu Việt Nam, tối đa 1 chữ số thập phân: 31,5 / 2.310.
String formatSensorNumber(double v) {
  final r = (v * 10).round() / 10;
  final isInt = r == r.roundToDouble();
  final s = isInt ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
  final parts = s.split('.');
  final neg = parts[0].startsWith('-');
  final digits = neg ? parts[0].substring(1) : parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${neg ? '-' : ''}$buf${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// "vừa xong", "5 phút trước", "2 giờ trước", "3 ngày trước".
String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return 'chưa có số đo';
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'vừa xong';
  if (d.inHours < 1) return '${d.inMinutes} phút trước';
  if (d.inDays < 1) return '${d.inHours} giờ trước';
  return '${d.inDays} ngày trước';
}
