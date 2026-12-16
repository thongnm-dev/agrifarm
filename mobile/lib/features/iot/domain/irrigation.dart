/// Điều khiển tưới thủ công (ADR-008, ADR-009, WF-14). Chỉ online: lệnh không xếp hàng khi mất mạng.
library;

double? _num(Object? v) => v == null ? null : double.tryParse(v.toString());
DateTime? _time(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
int? _int(Object? v) => (v as num?)?.toInt();
List<String> _strings(Object? v) => [for (final x in (v as List? ?? const [])) x.toString()];

/// Vị trí công tắc tủ điện. App chỉ bật được khi ở Tự động; Tay và Tắt do người ở vườn quyết định.
const panelModeLabels = {'AUTO': 'Tự động', 'MANUAL': 'Tay', 'OFF': 'Tắt'};

/// Lý do bộ điều khiển hoặc server từ chối lệnh, viết cho người làm vườn đọc.
String commandReasonLabel(String? code) => switch (code) {
  null || '' => 'Không rõ lý do',
  'PANEL_NOT_AUTO' => 'Công tắc tủ điện không ở vị trí Tự động',
  'ESTOP' || 'ESTOP_ACTIVE' => 'Nút dừng khẩn cấp ở tủ điện đang được nhấn',
  'INTERLOCK' => 'Bơm đã đủ số vùng mở cùng lúc',
  'ZONE_RUNNING' => 'Vùng đang tưới',
  'UNKNOWN_VALVE' => 'Bộ điều khiển không có van này',
  'DURATION' => 'Thời gian tưới vượt giới hạn của bộ điều khiển',
  'NO_ACK' => 'Bộ điều khiển không phản hồi trong 30 giây',
  'PUBLISH_FAILED' => 'Không gửi được lệnh tới bộ điều khiển',
  'EXPIRED' => 'Lệnh đến bộ điều khiển quá trễ nên bị bỏ',
  _ => code,
};

/// Lý do kết thúc một lần tưới.
String runEndLabel(String? code) => switch (code) {
  null => 'Đang tưới',
  'DONE' => 'Đủ thời gian',
  'STOPPED' => 'Dừng từ app',
  'STOP_ALL' => 'Dừng tất cả',
  'ESTOP' => 'Dừng khẩn cấp ở tủ',
  'PANEL' => 'Đổi công tắc tủ điện',
  'MAX_LITERS' => 'Đủ lượng nước tối đa',
  'POWER' => 'Mất điện',
  'STATE_SYNC' => 'Theo trạng thái thiết bị',
  _ => code,
};

const runSourceLabels = {'MANUAL': 'Từ app', 'AUTO': 'Tự động', 'LOCAL': 'Tại tủ điện'};

/// "45 giây", "12 phút", "1 giờ 5 phút".
String formatDuration(int sec) {
  if (sec < 60) return '$sec giây';
  final m = (sec / 60).round();
  if (m < 60) return '$m phút';
  final h = m ~/ 60;
  final r = m % 60;
  return r == 0 ? '$h giờ' : '$h giờ $r phút';
}

class IrrigationPump {
  const IrrigationPump({
    required this.id,
    required this.name,
    required this.deviceId,
    required this.deviceName,
    required this.channel,
    required this.maxOpenZones,
    required this.maxRunSec,
    this.flowLpm,
    this.on,
  });

  factory IrrigationPump.fromJson(Map<String, dynamic> j) => IrrigationPump(
    id: j['id'] as String,
    name: j['name'] as String,
    deviceId: j['device_id'] as String,
    deviceName: j['device_name'] as String? ?? '',
    channel: j['channel'] as String,
    maxOpenZones: _int(j['max_open_zones']) ?? 1,
    maxRunSec: _int(j['max_run_sec']) ?? 3600,
    flowLpm: _num(j['flow_lpm']),
    on: j['on'] as bool?,
  );

  final String id;
  final String name;
  final String deviceId;
  final String deviceName;
  final String channel;
  final int maxOpenZones;
  final int maxRunSec;
  final double? flowLpm;
  final bool? on;
}

class IrrigationCommand {
  const IrrigationCommand({
    required this.id,
    required this.action,
    required this.status,
    required this.createdAt,
    this.zoneId,
    this.durationSec,
    this.reason,
  });

  factory IrrigationCommand.fromJson(Map<String, dynamic> j) => IrrigationCommand(
    id: j['id'] as String,
    action: j['action'] as String,
    status: j['status'] as String,
    createdAt: _time(j['created_at']) ?? DateTime.now(),
    zoneId: j['zone_id'] as String?,
    durationSec: _int(j['duration_sec']),
    reason: j['reason'] as String?,
  );

  final String id;
  final String action;

  /// PENDING, ACCEPTED, REJECTED, EXPIRED.
  final String status;
  final DateTime createdAt;
  final String? zoneId;
  final int? durationSec;
  final String? reason;

  bool get pending => status == 'PENDING';
  bool get accepted => status == 'ACCEPTED';
  bool get failed => status == 'REJECTED' || status == 'EXPIRED';

  String get failureText => status == 'EXPIRED' ? commandReasonLabel(reason ?? 'NO_ACK') : commandReasonLabel(reason);
}

class IrrigationRun {
  const IrrigationRun({
    required this.id,
    required this.zoneId,
    required this.zoneName,
    required this.source,
    required this.startedAt,
    this.startedBy,
    this.plannedSec,
    this.endedAt,
    this.actualSec,
    this.liters,
    this.endReason,
  });

  factory IrrigationRun.fromJson(Map<String, dynamic> j) => IrrigationRun(
    id: j['id'] as String,
    zoneId: j['zone_id'] as String,
    zoneName: j['zone_name'] as String? ?? '',
    source: j['source'] as String? ?? 'MANUAL',
    startedAt: _time(j['started_at']) ?? DateTime.now(),
    startedBy: j['started_by'] as String?,
    plannedSec: _int(j['planned_sec']),
    endedAt: _time(j['ended_at']),
    actualSec: _int(j['actual_sec']),
    liters: _num(j['liters']),
    endReason: j['end_reason'] as String?,
  );

  final String id;
  final String zoneId;
  final String zoneName;
  final String source;
  final DateTime startedAt;
  final String? startedBy;
  final int? plannedSec;
  final DateTime? endedAt;
  final int? actualSec;
  final double? liters;
  final String? endReason;

  bool get open => endedAt == null;

  /// Thời điểm dự kiến tự tắt (bộ điều khiển tự đếm giờ, không phụ thuộc mạng).
  DateTime? get plannedEnd => plannedSec == null ? null : startedAt.add(Duration(seconds: plannedSec!));
}

class IrrigationZone {
  const IrrigationZone({
    required this.id,
    required this.name,
    required this.orchardId,
    required this.orchardName,
    required this.pumpId,
    required this.pumpName,
    required this.deviceId,
    required this.deviceName,
    required this.valveChannel,
    required this.maxRunSec,
    required this.dailyMaxSec,
    required this.dailyMaxStarts,
    required this.deviceOnline,
    required this.usedTodaySec,
    required this.startsToday,
    required this.canStart,
    this.blockIds = const [],
    this.blockNames = const [],
    this.sensorIds = const [],
    this.maxLiters,
    this.panelMode,
    this.estop,
    this.stateAt,
    this.valveOpen,
    this.pumpOn,
    this.running,
    this.pending,
    this.soilMoisture,
    this.moistureAt,
    this.moistureLevel,
    this.thresholdLow,
    this.thresholdHigh,
    this.blockedReason,
  });

  factory IrrigationZone.fromJson(Map<String, dynamic> j) => IrrigationZone(
    id: j['id'] as String,
    name: j['name'] as String,
    orchardId: j['orchard_id'] as String,
    orchardName: j['orchard_name'] as String? ?? '',
    pumpId: j['pump_id'] as String,
    pumpName: j['pump_name'] as String? ?? '',
    deviceId: j['device_id'] as String,
    deviceName: j['device_name'] as String? ?? '',
    valveChannel: j['valve_channel'] as String,
    maxRunSec: _int(j['max_run_sec']) ?? 900,
    dailyMaxSec: _int(j['daily_max_sec']) ?? 2700,
    dailyMaxStarts: _int(j['daily_max_starts']) ?? 3,
    blockIds: _strings(j['block_ids']),
    blockNames: _strings(j['block_names']),
    sensorIds: _strings(j['sensor_ids']),
    maxLiters: _num(j['max_liters']),
    deviceOnline: j['device_online'] == true,
    panelMode: j['panel_mode'] as String?,
    estop: j['estop'] as bool?,
    stateAt: _time(j['state_at']),
    valveOpen: j['valve_open'] as bool?,
    pumpOn: j['pump_on'] as bool?,
    running: j['running'] == null ? null : IrrigationRun.fromJson(j['running'] as Map<String, dynamic>),
    pending: j['pending_command'] == null
        ? null
        : IrrigationCommand.fromJson(j['pending_command'] as Map<String, dynamic>),
    usedTodaySec: _int(j['used_today_sec']) ?? 0,
    startsToday: _int(j['starts_today']) ?? 0,
    soilMoisture: _num(j['soil_moisture']),
    moistureAt: _time(j['moisture_at']),
    moistureLevel: j['moisture_level'] as String?,
    thresholdLow: _num(j['threshold_low']),
    thresholdHigh: _num(j['threshold_high']),
    canStart: j['can_start'] == true,
    blockedReason: j['blocked_reason'] as String?,
  );

  final String id;
  final String name;
  final String orchardId;
  final String orchardName;
  final String pumpId;
  final String pumpName;
  final String deviceId;
  final String deviceName;
  final String valveChannel;
  final int maxRunSec;
  final int dailyMaxSec;
  final int dailyMaxStarts;
  final List<String> blockIds;
  final List<String> blockNames;
  final List<String> sensorIds;
  final double? maxLiters;

  final bool deviceOnline;
  final String? panelMode;
  final bool? estop;
  final DateTime? stateAt;
  final bool? valveOpen;
  final bool? pumpOn;
  final IrrigationRun? running;
  final IrrigationCommand? pending;
  final int usedTodaySec;
  final int startsToday;
  final double? soilMoisture;
  final DateTime? moistureAt;
  final String? moistureLevel;
  final double? thresholdLow;
  final double? thresholdHigh;
  final bool canStart;
  final String? blockedReason;

  /// Chỉ hiện "Đang tưới" khi bộ điều khiển đã báo van mở (WF-14), không dựa vào lệnh vừa gửi.
  bool get isRunning => running != null || valveOpen == true;

  /// Số phút còn được tưới hôm nay, không vượt quá một lần tưới.
  int get remainingTodaySec => (dailyMaxSec - usedTodaySec).clamp(0, maxRunSec);

  String get location => blockNames.isEmpty ? orchardName : '$orchardName · ${blockNames.join(', ')}';
}

class ZoneList {
  const ZoneList({required this.zones, required this.canControl});

  factory ZoneList.fromJson(Map<String, dynamic> j) => ZoneList(
    zones: [for (final z in (j['items'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationZone.fromJson(z)],
    canControl: j['can_control'] == true,
  );

  final List<IrrigationZone> zones;

  /// Người dùng hiện tại được bật/tắt và cấu hình tưới (server vẫn kiểm tra lại mỗi lệnh).
  final bool canControl;
}

class ZoneDetail {
  const ZoneDetail({required this.zone, required this.runs});

  factory ZoneDetail.fromJson(Map<String, dynamic> j) => ZoneDetail(
    zone: IrrigationZone.fromJson(j['zone'] as Map<String, dynamic>),
    runs: [for (final r in (j['runs'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationRun.fromJson(r)],
  );

  final IrrigationZone zone;
  final List<IrrigationRun> runs;
}
