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
  'DAILY_LIMIT' => 'Đã đủ giới hạn tưới trong ngày',
  'UNKNOWN_ACTION' => 'Bộ điều khiển không hiểu lệnh',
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
  'MOISTURE_REACHED' => 'Đủ độ ẩm',
  'NO_RISE' => 'Độ ẩm không tăng',
  'RULE_OFF' => 'Luật tự động bị tắt',
  'STALE' => 'Số đo độ ẩm quá cũ',
  _ => code,
};

const runSourceLabels = {'MANUAL': 'Từ app', 'AUTO': 'Luật tự động', 'LOCAL': 'Tại tủ điện'};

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
    this.rule,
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
    rule: j['rule'] == null ? null : RuleSummary.fromJson(j['rule'] as Map<String, dynamic>),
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

  /// Luật tưới tự động của vùng; null = chưa có.
  final RuleSummary? rule;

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

// ---------------------------------------------------------------------------
// Luật tưới tự động (ADR-009). Luật chạy trên bộ điều khiển; app chỉ cấu hình và theo dõi.
// ---------------------------------------------------------------------------

/// Trạng thái luật: NONE, OFF, PAUSED, NO_SENSOR, PENDING, ACTIVE.
String ruleStateLabel(String state) => switch (state) {
  'NONE' => 'Chưa cài đặt',
  'OFF' => 'Đang tắt',
  'PAUSED' => 'Tạm dừng',
  'NO_SENSOR' => 'Thiếu cảm biến đã hiệu chuẩn',
  'PENDING' => 'Chờ bộ điều khiển nhận',
  'ACTIVE' => 'Đang áp dụng',
  _ => state,
};

/// Giai đoạn nhà vườn thường xiết nước: mặc định không tưới tự động.
const waterStressStages = {'FLOWERING_PREPARATION', 'FLOWER_INDUCTION'};

class RuleSummary {
  const RuleSummary({required this.id, required this.state, required this.enabled, this.startBelow, this.stopAbove, this.pausedReason, this.pausedStageName, this.pausedDetail});

  factory RuleSummary.fromJson(Map<String, dynamic> j) => RuleSummary(
    id: j['id'] as String,
    state: j['state'] as String? ?? 'OFF',
    enabled: j['enabled'] == true,
    startBelow: _num(j['start_below']),
    stopAbove: _num(j['stop_above']),
    pausedReason: j['paused_reason'] as String?,
    pausedStageName: j['paused_stage_name'] as String?,
    pausedDetail: j['paused_detail'] as String?,
  );

  final String id;
  final String state;
  final bool enabled;
  final double? startBelow;
  final double? stopAbove;
  final String? pausedReason;
  final String? pausedStageName;
  final String? pausedDetail;

  bool get paused => state == 'PAUSED';
}

class StageOption {
  const StageOption(this.code, this.name);
  factory StageOption.fromJson(Map<String, dynamic> j) => StageOption(j['code'] as String, j['name'] as String);
  final String code;
  final String name;
}

class RuleWindow {
  const RuleWindow(this.from, this.to);
  factory RuleWindow.fromJson(Map<String, dynamic> j) => RuleWindow(j['from'] as String, j['to'] as String);
  final String from;
  final String to;
  Map<String, String> toJson() => {'from': from, 'to': to};
  String get label => '$from–$to';
}

class IrrigationRule {
  const IrrigationRule({
    required this.id,
    required this.enabled,
    required this.startBelow,
    required this.stopAbove,
    required this.runSec,
    required this.minGapSec,
    required this.noRiseSec,
    required this.windows,
    required this.allowedStages,
    this.pausedReason,
    this.pausedStage,
    this.pausedStageName,
    this.pausedDetail,
    this.pausedAt,
  });

  factory IrrigationRule.fromJson(Map<String, dynamic> j) => IrrigationRule(
    id: j['id'] as String,
    enabled: j['enabled'] == true,
    startBelow: _num(j['start_below']) ?? 0,
    stopAbove: _num(j['stop_above']) ?? 0,
    runSec: _int(j['run_sec']) ?? 600,
    minGapSec: _int(j['min_gap_sec']) ?? 3600,
    noRiseSec: _int(j['no_rise_sec']) ?? 1200,
    windows: [for (final w in (j['windows'] as List? ?? const []).cast<Map<String, dynamic>>()) RuleWindow.fromJson(w)],
    allowedStages: _strings(j['allowed_stages']),
    pausedReason: j['paused_reason'] as String?,
    pausedStage: j['paused_stage'] as String?,
    pausedStageName: j['paused_stage_name'] as String?,
    pausedDetail: j['paused_detail'] as String?,
    pausedAt: _time(j['paused_at']),
  );

  final String id;
  final bool enabled;
  final double startBelow;
  final double stopAbove;
  final int runSec;
  final int minGapSec;
  final int noRiseSec;
  final List<RuleWindow> windows;
  final List<String> allowedStages;
  final String? pausedReason;
  final String? pausedStage;
  final String? pausedStageName;
  final String? pausedDetail;
  final DateTime? pausedAt;
}

class RuleView {
  const RuleView({
    required this.state,
    required this.stages,
    required this.defaultStages,
    required this.currentStages,
    required this.usableSensors,
    required this.maxRunSec,
    this.rule,
  });

  factory RuleView.fromJson(Map<String, dynamic> j) => RuleView(
    rule: j['rule'] == null ? null : IrrigationRule.fromJson(j['rule'] as Map<String, dynamic>),
    state: j['state'] as String? ?? 'NONE',
    stages: [for (final s in (j['stages'] as List? ?? const []).cast<Map<String, dynamic>>()) StageOption.fromJson(s)],
    defaultStages: _strings(j['default_stages']),
    currentStages: [
      for (final s in (j['current_stages'] as List? ?? const []).cast<Map<String, dynamic>>()) StageOption.fromJson(s),
    ],
    usableSensors: _int(j['usable_sensors']) ?? 0,
    maxRunSec: _int(j['max_run_sec']) ?? 900,
  );

  final IrrigationRule? rule;
  final String state;
  final List<StageOption> stages;
  final List<String> defaultStages;
  final List<StageOption> currentStages;
  final int usableSensors;
  final int maxRunSec;
}
