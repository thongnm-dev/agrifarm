import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../shared_providers.dart';
import '../domain/irrigation.dart';
import 'iot_repository.dart';

/// Lệnh tưới luôn gọi thẳng server và không bao giờ xếp hàng chờ mạng (ADR-009 quy tắc 2).
class IrrigationRepository {
  IrrigationRepository(this._api);
  final ApiClient _api;

  String _base(String farmId) => '/farms/$farmId/iot';

  Future<IrrigationCommand> start(String farmId, String zoneId, {int? durationMin}) async =>
      IrrigationCommand.fromJson(
        await _api.post('${_base(farmId)}/zones/$zoneId/start', body: {'duration_min': ?durationMin}),
      );

  Future<IrrigationCommand> stop(String farmId, String zoneId) async =>
      IrrigationCommand.fromJson(await _api.post('${_base(farmId)}/zones/$zoneId/stop'));

  Future<List<IrrigationCommand>> stopAll(String farmId) async {
    final res = await _api.post('${_base(farmId)}/irrigation/stop-all');
    return [for (final c in (res['items'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationCommand.fromJson(c)];
  }

  Future<IrrigationCommand> command(String farmId, String id) async =>
      IrrigationCommand.fromJson(await _api.get('${_base(farmId)}/commands/$id'));

  /// Chờ bộ điều khiển xác nhận (tối đa thời hạn lệnh 30 giây + vài giây trễ mạng).
  Future<IrrigationCommand> waitForAck(
    String farmId,
    IrrigationCommand cmd, {
    Duration every = const Duration(seconds: 2),
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final deadline = DateTime.now().add(timeout);
    var c = cmd;
    while (c.pending && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(every);
      c = await command(farmId, c.id);
    }
    return c;
  }

  Future<List<IrrigationPump>> pumps(String farmId) async {
    final res = await _api.get('${_base(farmId)}/pumps');
    return [for (final p in (res['items'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationPump.fromJson(p)];
  }

  Future<IrrigationPump> savePump(
    String farmId, {
    String? id,
    required String name,
    required String deviceId,
    required String channel,
    required int maxOpenZones,
    required int maxRunMin,
    String? flowLpm,
  }) async {
    final body = {
      'name': name,
      'device_id': deviceId,
      'channel': channel,
      'max_open_zones': maxOpenZones,
      'max_run_min': maxRunMin,
      'flow_lpm': flowLpm,
    };
    final res = id == null
        ? await _api.post('${_base(farmId)}/pumps', body: body)
        : await _api.put('${_base(farmId)}/pumps/$id', body: body);
    return IrrigationPump.fromJson(res);
  }

  Future<void> deletePump(String farmId, String id) => _api.post('${_base(farmId)}/pumps/$id/delete');

  Future<IrrigationZone> saveZone(
    String farmId, {
    String? id,
    required String name,
    required String orchardId,
    required List<String> blockIds,
    required String pumpId,
    required String valveChannel,
    required int maxRunMin,
    required int dailyMaxMin,
    required int dailyMaxStarts,
    String? maxLiters,
    required List<String> sensorIds,
  }) async {
    final body = {
      'name': name,
      'orchard_id': orchardId,
      'block_ids': blockIds,
      'pump_id': pumpId,
      'valve_channel': valveChannel,
      'max_run_min': maxRunMin,
      'daily_max_min': dailyMaxMin,
      'daily_max_starts': dailyMaxStarts,
      'max_liters': maxLiters,
      'sensor_ids': sensorIds,
    };
    final res = id == null
        ? await _api.post('${_base(farmId)}/zones', body: body)
        : await _api.put('${_base(farmId)}/zones/$id', body: body);
    return IrrigationZone.fromJson(res);
  }

  Future<void> deleteZone(String farmId, String id) => _api.post('${_base(farmId)}/zones/$id/delete');

  Future<RuleView> rule(String farmId, String zoneId) async =>
      RuleView.fromJson(await _api.get('${_base(farmId)}/zones/$zoneId/rule'));

  Future<RuleView> saveRule(
    String farmId,
    String zoneId, {
    required bool enabled,
    required String startBelow,
    required String stopAbove,
    required int runMin,
    required int minGapMin,
    required int noRiseMin,
    required List<RuleWindow> windows,
    required List<String> allowedStages,
  }) async => RuleView.fromJson(
    await _api.put('${_base(farmId)}/zones/$zoneId/rule', body: {
      'enabled': enabled,
      'start_below': startBelow,
      'stop_above': stopAbove,
      'run_min': runMin,
      'min_gap_min': minGapMin,
      'no_rise_min': noRiseMin,
      'windows': [for (final w in windows) w.toJson()],
      'allowed_stages': allowedStages,
    }),
  );

  Future<RuleView> resumeRule(String farmId, String zoneId) async =>
      RuleView.fromJson(await _api.post('${_base(farmId)}/zones/$zoneId/rule/resume'));

  Future<List<IrrigationRun>> runs(String farmId, {String? zoneId, int limit = 100}) async {
    final res = await _api.get('${_base(farmId)}/runs', query: {'zone_id': ?zoneId, 'limit': '$limit'});
    return [for (final r in (res['items'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationRun.fromJson(r)];
  }
}

final irrigationRepositoryProvider = Provider<IrrigationRepository>(
  (ref) => IrrigationRepository(ref.watch(apiClientProvider)),
);

/// Danh sách vùng tưới kèm trạng thái. Bản đã tải giữ lại để xem khi mất mạng (stale: không cho bật/tắt).
final zonesProvider = FutureProvider.autoDispose<Cached<ZoneList>?>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  final timer = Timer(iotRefreshInterval, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet('iot:zones:${farm.id}', '/farms/${farm.id}/iot/zones');
  return c == null ? null : Cached(ZoneList.fromJson(c.value), c.fetchedAt, stale: c.stale);
});

final zoneDetailProvider = FutureProvider.autoDispose.family<Cached<ZoneDetail>?, String>((ref, id) async {
  final farm = ref.watch(currentFarmProvider);
  final timer = Timer(iotRefreshInterval, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet('iot:zone:$id', '/farms/${farm.id}/iot/zones/$id');
  return c == null ? null : Cached(ZoneDetail.fromJson(c.value), c.fetchedAt, stale: c.stale);
});

/// Luật tưới tự động của một vùng (chỉ online: cấu hình an toàn không sửa khi mất mạng).
final ruleProvider = FutureProvider.autoDispose.family<RuleView, String>((ref, zoneId) async {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(irrigationRepositoryProvider).rule(farm.id, zoneId);
});

/// Nhật ký tưới cả trang trại: thủ công, tự động, tại tủ điện.
final irrigationLogProvider = FutureProvider.autoDispose<Cached<List<IrrigationRun>>?>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet('iot:runs:${farm.id}', '/farms/${farm.id}/iot/runs', query: {'limit': '100'});
  if (c == null) return null;
  final runs = [
    for (final r in (c.value['items'] as List? ?? const []).cast<Map<String, dynamic>>()) IrrigationRun.fromJson(r),
  ];
  return Cached(runs, c.fetchedAt, stale: c.stale);
});

final pumpsProvider = FutureProvider.autoDispose<List<IrrigationPump>>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(irrigationRepositoryProvider).pumps(farm.id);
});

/// Đổi http(s)://host/api/v1 thành ws(s)://host/api/v1/farms/{id}/iot/live.
@visibleForTesting
Uri liveUri(String apiBaseUrl, String farmId) {
  final base = Uri.parse(apiBaseUrl);
  return base.replace(
    scheme: base.scheme == 'https' ? 'wss' : 'ws',
    path: '${base.path}/farms/$farmId/iot/live',
  );
}

/// Kết nối WebSocket nhận sự kiện trạng thái/số đo (ADR-008). Có sự kiện thì tải lại màn đang mở.
/// Mất kết nối thì thử lại với thời gian chờ tăng dần; trong lúc đó màn vẫn tự tải lại mỗi 30 giây.
final iotLiveProvider = Provider.autoDispose<void>((ref) {
  final farm = ref.watch(currentFarmProvider);
  final storage = ref.watch(tokenStorageProvider);
  WebSocket? socket;
  Timer? retry;
  Timer? debounce;
  var disposed = false;
  var attempt = 0;
  final kinds = <String>{};
  late final void Function() scheduleRetry;

  void flush() {
    if (kinds.contains('reading') || kinds.contains('state')) ref.invalidate(iotOverviewProvider);
    if (kinds.isNotEmpty) {
      ref.invalidate(zonesProvider);
      ref.invalidate(zoneDetailProvider);
      ref.invalidate(irrigationLogProvider);
    }
    if (kinds.contains('rule') || kinds.contains('state')) ref.invalidate(ruleProvider);
    kinds.clear();
  }

  Future<void> connect() async {
    if (disposed) return;
    try {
      final s = await storage.read();
      if (s == null || disposed) return;
      final ws = await WebSocket.connect(
        liveUri(Env.apiBaseUrl, farm.id).toString(),
        headers: {'Authorization': 'Bearer ${s.accessToken}', 'X-App-Version': Env.appVersion},
      ).timeout(const Duration(seconds: 10));
      if (disposed) {
        await ws.close();
        return;
      }
      socket = ws;
      attempt = 0;
      ws.pingInterval = const Duration(seconds: 25);
      ws.listen(
        (data) {
          try {
            final kind = (jsonDecode(data as String) as Map)['kind'] as String?;
            if (kind == null || kind == 'hello') return;
            kinds.add(kind);
            // Gom các sự kiện liên tiếp (một bộ điều khiển báo nhiều kênh cùng lúc).
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 500), flush);
          } catch (_) {}
        },
        onDone: () => scheduleRetry(),
        onError: (_) => scheduleRetry(),
        cancelOnError: true,
      );
    } catch (_) {
      scheduleRetry();
    }
  }

  void scheduleRetryImpl() {
    if (disposed) return;
    socket = null;
    retry?.cancel();
    attempt++;
    final secs = [2, 5, 10, 30, 60][(attempt - 1).clamp(0, 4)];
    retry = Timer(Duration(seconds: secs), connect);
  }

  scheduleRetry = scheduleRetryImpl;
  unawaited(connect());
  ref.onDispose(() {
    disposed = true;
    retry?.cancel();
    debounce?.cancel();
    socket?.close();
  });
});
