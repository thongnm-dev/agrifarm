import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show Cached;
import '../domain/weather.dart';

/// Dự báo thời tiết lấy qua backend (ADR-013). Mất mạng thì dùng bản đã lưu gần nhất trên máy.
class WeatherRepository {
  WeatherRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  Future<Cached<Map<String, dynamic>>?> _get(String key, String path) async {
    try {
      final res = await _api.get(path);
      final now = DateTime.now();
      await _db
          .into(_db.cachedResponses)
          .insertOnConflictUpdate(db.CachedResponsesCompanion.insert(key: key, body: jsonEncode(res), fetchedAt: now));
      return Cached(res, now);
    } on ApiException catch (e) {
      if (!e.isNetwork) rethrow;
      final row = await (_db.select(_db.cachedResponses)..where((t) => t.key.equals(key))).getSingleOrNull();
      if (row == null) return null;
      return Cached(jsonDecode(row.body) as Map<String, dynamic>, row.fetchedAt, stale: true);
    }
  }

  Future<Cached<WeatherOverview>?> overview(String farmId) async {
    final c = await _get('weather:overview:$farmId', '/farms/$farmId/weather/overview');
    return c == null ? null : Cached(WeatherOverview.fromJson(c.value), c.fetchedAt, stale: c.stale);
  }

  Future<Cached<OrchardWeather>?> orchard(String farmId, String orchardId) async {
    final c = await _get('weather:orchard:$orchardId', '/farms/$farmId/weather/orchards/$orchardId');
    return c == null ? null : Cached(OrchardWeather.fromJson(c.value), c.fetchedAt, stale: c.stale);
  }

  Future<AdvisoryRule> rule(String farmId) async =>
      AdvisoryRule.fromJson(await _api.get('/farms/$farmId/weather/advisory-rule'));

  Future<AdvisoryRule> saveRule(String farmId, AdvisoryRule r) async =>
      AdvisoryRule.fromJson(await _api.put('/farms/$farmId/weather/advisory-rule', body: r.toJson()));
}

final weatherRepositoryProvider =
    Provider<WeatherRepository>((ref) => WeatherRepository(ref.watch(apiClientProvider), ref.watch(databaseProvider)));

final weatherOverviewProvider = FutureProvider.autoDispose<Cached<WeatherOverview>?>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(weatherRepositoryProvider).overview(farm.id);
});

final orchardWeatherProvider = FutureProvider.autoDispose.family<Cached<OrchardWeather>?, String>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(weatherRepositoryProvider).orchard(farm.id, orchardId);
});

final advisoryRuleProvider = FutureProvider.autoDispose<AdvisoryRule>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(weatherRepositoryProvider).rule(farm.id);
});
