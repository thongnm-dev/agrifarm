import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' as db;
import '../../activity/domain/activity.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/domain/finance.dart';
import '../../inventory/presentation/purchases_screen.dart' show purchasesProvider;
import '../../shared_providers.dart';

const _limit = 500;

final _draftActivitiesProvider = StreamProvider.autoDispose.family<List<ActivityEntry>, String?>((ref, orchardId) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(activityRepositoryProvider).watch(farm.id, orchardId: orchardId, status: 'DRAFT', limit: _limit);
});

final _draftLedgerProvider =
    StreamProvider.autoDispose.family<List<db.LedgerRecord>, ({String kind, String? orchardId})>((ref, k) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).watch(farm.id, k.kind, orchardId: k.orchardId, status: 'DRAFT', limit: _limit);
});

/// Bản nháp chưa xác nhận, theo loại. Phiếu nhập kho không gắn vườn nên chỉ có khi xem tất cả vườn.
class Drafts {
  const Drafts({this.activities = const [], this.harvests = const [], this.transactions = const [], this.sales = const [], this.purchases = const []});
  final List<ActivityEntry> activities;
  final List<db.LedgerRecord> harvests;
  final List<db.LedgerRecord> transactions;
  final List<db.LedgerRecord> sales;
  final List<Map<String, dynamic>> purchases;

  int get count => activities.length + harvests.length + transactions.length + sales.length + purchases.length;

  /// "2 nhật ký · 1 thu hoạch"
  String get summary => [
    if (activities.isNotEmpty) '${activities.length} nhật ký',
    if (harvests.isNotEmpty) '${harvests.length} thu hoạch',
    if (transactions.isNotEmpty) '${transactions.length} thu chi',
    if (sales.isNotEmpty) '${sales.length} phiếu bán',
    if (purchases.isNotEmpty) '${purchases.length} phiếu nhập kho',
  ].join(' · ');
}

/// Một nguồn cho Tổng quan, Thu chi, chuông và màn Bản nháp, để số đếm luôn khớp với danh sách.
/// orchardId = null là cả trang trại.
final draftsProvider = Provider.autoDispose.family<Drafts, String?>((ref, orchardId) {
  final withMoney = canSeeMoney(ref.watch(currentFarmProvider).role);
  List<db.LedgerRecord> ledger(String kind) => ref.watch(_draftLedgerProvider((kind: kind, orchardId: orchardId))).value ?? const [];
  return Drafts(
    activities: ref.watch(_draftActivitiesProvider(orchardId)).value ?? const [],
    harvests: ledger(LedgerKind.harvest),
    transactions: withMoney ? ledger(LedgerKind.financeTxn) : const [],
    sales: withMoney ? ledger(LedgerKind.sale) : const [],
    purchases: withMoney && orchardId == null
        ? [for (final p in ref.watch(purchasesProvider).value ?? const <Map<String, dynamic>>[]) if (p['status'] == 'DRAFT') p]
        : const [],
  );
});
