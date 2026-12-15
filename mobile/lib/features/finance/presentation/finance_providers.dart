import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' as db;
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../domain/finance.dart';

typedef ScopeKey = ({String? orchardId, String period});
typedef LedgerKey = ({String kind, String? orchardId});

Map<String, dynamic> _query(ScopeKey k) => {'period': k.period, 'orchard_id': ?k.orchardId};

String _cacheKey(String what, String farmId, ScopeKey k) => '$what:$farmId:${k.orchardId ?? 'all'}:${k.period}';

/// Tổng thu chi của kỳ (WF-10). null khi chưa từng tải được và đang mất mạng.
final financeSummaryProvider = FutureProvider.autoDispose.family<Cached<FinanceSummary>?, ScopeKey>((ref, k) async {
  final farm = ref.watch(currentFarmProvider);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet(_cacheKey('summary', farm.id, k), '/farms/${farm.id}/finance/summary', query: _query(k));
  return c == null ? null : Cached(FinanceSummary.fromJson(c.value), c.fetchedAt, stale: c.stale);
});

/// Báo cáo tài chính (WF-26).
final financeReportProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, ScopeKey>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(_cacheKey('report', farm.id, k), '/farms/${farm.id}/finance/report', query: _query(k));
});

/// Số liệu Tổng quan (WF-02) theo phạm vi; chart = '6m' | 'season'.
final dashboardDataProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, ({String? orchardId, String chart})>((
  ref,
  k,
) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'dashboard:${farm.id}:${k.orchardId ?? 'all'}:${k.chart}',
        '/farms/${farm.id}/dashboard',
        query: {'chart': k.chart, 'orchard_id': ?k.orchardId},
      );
});

/// Sản lượng mùa vụ (WF-05).
final cycleYieldProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, String>((ref, cycleId) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet('yield:$cycleId', '/farms/${farm.id}/crop-cycles/$cycleId/yield');
});

final ledgerProvider = StreamProvider.family<List<db.LedgerRecord>, LedgerKey>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).watch(farm.id, k.kind, orchardId: k.orchardId);
});

final ledgerRecordProvider = StreamProvider.family<db.LedgerRecord?, String>(
  (ref, id) => ref.watch(financeRepositoryProvider).watchOne(id),
);
