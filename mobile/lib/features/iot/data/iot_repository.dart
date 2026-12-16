import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../shared_providers.dart';
import '../domain/iot.dart';

/// Thao tác IoT luôn gọi thẳng server: thêm/gỡ thiết bị, ngưỡng, hiệu chuẩn không xếp hàng offline (ADR-016).
class IotRepository {
  IotRepository(this._api);
  final ApiClient _api;

  String _base(String farmId) => '/farms/$farmId/iot';

  Future<IotDevice> claim(
    String farmId, {
    required String serial,
    required String claimCode,
    String? name,
    String? orchardId,
    String? blockId,
  }) async => IotDevice.fromJson(
    await _api.post(
      '${_base(farmId)}/devices/claim',
      body: {
        'serial': serial,
        'claim_code': claimCode,
        'name': ?name,
        'orchard_id': ?orchardId,
        'block_id': ?blockId,
      },
    ),
  );

  Future<IotDevice> updateDevice(
    String farmId,
    String id, {
    required String name,
    String? orchardId,
    String? blockId,
  }) async => IotDevice.fromJson(
    await _api.put(
      '${_base(farmId)}/devices/$id',
      body: {'name': name, 'orchard_id': orchardId, 'block_id': blockId},
    ),
  );

  Future<void> removeDevice(String farmId, String id) => _api.post('${_base(farmId)}/devices/$id/remove');

  Future<IotSensor> updateSensor(
    String farmId,
    String id, {
    String? name,
    String? thresholdLow,
    String? thresholdHigh,
    int? staleAfterMin,
    String? orchardId,
    String? blockId,
  }) async => IotSensor.fromJson(
    await _api.put(
      '${_base(farmId)}/sensors/$id',
      body: {
        'name': name,
        'threshold_low': thresholdLow,
        'threshold_high': thresholdHigh,
        'stale_after_min': staleAfterMin,
        'orchard_id': orchardId,
        'block_id': blockId,
      },
    ),
  );

  Future<IotSensor> calibrate(
    String farmId,
    String id, {
    required String rawDry,
    required String vwcDry,
    required String rawWet,
    required String vwcWet,
  }) async => IotSensor.fromJson(
    await _api.post(
      '${_base(farmId)}/sensors/$id/calibration',
      body: {'raw_dry': rawDry, 'vwc_dry': vwcDry, 'raw_wet': rawWet, 'vwc_wet': vwcWet},
    ),
  );
}

final iotRepositoryProvider = Provider<IotRepository>((ref) => IotRepository(ref.watch(apiClientProvider)));

/// Màn giám sát tự tải lại mỗi 30 giây khi đang mở (cập nhật trực tiếp qua WebSocket ở PR điều khiển tưới).
const iotRefreshInterval = Duration(seconds: 30);

void _autoRefresh(Ref ref) {
  final timer = Timer(iotRefreshInterval, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

/// Toàn bộ thiết bị, cảm biến, tổng hợp theo vườn và cảnh báo của trang trại.
/// null khi chưa từng tải được và đang mất mạng.
final iotOverviewProvider = FutureProvider.autoDispose<Cached<IotOverview>?>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  _autoRefresh(ref);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet('iot:overview:${farm.id}', '/farms/${farm.id}/iot/overview');
  return c == null ? null : Cached(IotOverview.fromJson(c.value), c.fetchedAt, stale: c.stale);
});

typedef HistoryKey = ({String sensorId, String period});

final sensorHistoryProvider = FutureProvider.autoDispose.family<Cached<SensorHistory>?, HistoryKey>((ref, k) async {
  final farm = ref.watch(currentFarmProvider);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'iot:history:${k.sensorId}:${k.period}',
        '/farms/${farm.id}/iot/sensors/${k.sensorId}/readings',
        query: {'period': k.period},
      );
  return c == null ? null : Cached(SensorHistory.fromJson(c.value), c.fetchedAt, stale: c.stale);
});
