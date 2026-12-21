import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';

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
  ref.watch(syncGenerationProvider);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet(_cacheKey('summary', farm.id, k), '/farms/${farm.id}/finance/summary', query: _query(k));
  return c == null ? null : Cached(FinanceSummary.fromJson(c.value), c.fetchedAt, stale: c.stale);
});

/// Báo cáo tài chính (WF-26).
final financeReportProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, ScopeKey>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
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
  ref.watch(syncGenerationProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'dashboard:${farm.id}:${k.orchardId ?? 'all'}:${k.chart}',
        '/farms/${farm.id}/dashboard',
        query: {'chart': k.chart, 'orchard_id': ?k.orchardId},
      );
});

/// Lợi nhuận mùa vụ hiện tại của từng vườn (dòng "Lợi nhuận" trên thẻ vườn, mockup M1-2): orchard_id → số tiền.
final orchardProfitsProvider = FutureProvider.autoDispose<Map<String, double>>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
  final c = await ref
      .watch(financeRepositoryProvider)
      .cachedGet('orchard-profits:${farm.id}', '/farms/${farm.id}/reports/orchards', query: {'period': 'season'});
  final items = ((c?.value['items'] as List?) ?? const []).cast<Map<String, dynamic>>();
  return {for (final i in items) i['orchard_id'] as String: money(i['profit_vnd'])};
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

/// Báo cáo dòng tiền (Phase 1b): tiền thực thu, thực chi theo ngày thanh toán.
final cashFlowProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, ScopeKey>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(_cacheKey('cashflow', farm.id, k), '/farms/${farm.id}/finance/cashflow', query: _query(k));
});

/// Danh sách mùa vụ kèm số tóm tắt (so sánh giữa các vụ).
final seasonsProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, String?>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'seasons:${farm.id}:${orchardId ?? 'all'}',
        '/farms/${farm.id}/finance/seasons',
        query: {'orchard_id': ?orchardId},
      );
});

/// Báo cáo một mùa vụ: chi phí, doanh thu, sản lượng, giá thành/kg.
final seasonReportProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, String>((ref, cycleId) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet('season:$cycleId', '/farms/${farm.id}/finance/seasons/$cycleId');
});

/// Báo cáo mở rộng: kind = orchards | materials | labor | sales. So sánh vườn luôn lấy cả trang trại.
typedef ExtendedKey = ({String kind, String? orchardId, String period});

final extendedReportProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, ExtendedKey>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
  final scope = (orchardId: k.kind == 'orchards' ? null : k.orchardId, period: k.period);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(_cacheKey('ext-${k.kind}', farm.id, scope), '/farms/${farm.id}/reports/${k.kind}', query: _query(scope));
});

/// Phân tích mùa vụ (Phase 5): nhiều mùa vụ kèm chỉ số, thay đổi so với vụ trước và bình quân.
final seasonAnalyticsProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, String?>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'season-analytics:${farm.id}:${orchardId ?? 'all'}',
        '/farms/${farm.id}/analytics/seasons',
        query: {'orchard_id': ?orchardId},
      );
});

/// Xu hướng theo tháng và bất thường (Phase 5).
final trendsProvider = FutureProvider.autoDispose.family<Cached<Map<String, dynamic>>?, String?>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref
      .watch(financeRepositoryProvider)
      .cachedGet(
        'trends:${farm.id}:${orchardId ?? 'all'}',
        '/farms/${farm.id}/analytics/trends',
        query: {'orchard_id': ?orchardId},
      );
});
