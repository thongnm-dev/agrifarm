import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/util/formatters.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/record_sheet.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

final purchasesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final farm = ref.watch(currentFarmProvider);
  ref.watch(syncGenerationProvider);
  // Giữ bản gần nhất trên máy để lúc mất mạng vẫn thấy và đếm được phiếu nháp.
  final c = await ref.watch(financeRepositoryProvider).cachedGet('purchases:${farm.id}', '/farms/${farm.id}/purchases');
  if (c == null) throw const ApiException('NETWORK', 'Không kết nối được máy chủ');
  return (c.value['items'] as List? ?? const []).cast<Map<String, dynamic>>();
});

/// Phiếu nhập kho gần đây. Trước đây phiếu "Lưu nháp" không có chỗ nào để xác nhận (kho không được cộng).
class PurchasesScreen extends ConsumerStatefulWidget {
  const PurchasesScreen({super.key, this.draftsOnly = false});
  final bool draftsOnly;

  @override
  ConsumerState<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends ConsumerState<PurchasesScreen> {
  late bool _drafts = widget.draftsOnly;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(purchasesProvider);
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    final draftCount = async.value?.where((p) => p['status'] == 'DRAFT').length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Phiếu nhập kho')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/purchases/new');
                ref.invalidate(purchasesProvider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Nhập kho'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChipScrollRow(
              padding: pagePadding(context, top: 0, bottom: 0),
              children: [
                ChoiceChip(label: const Text('Tất cả'), selected: !_drafts, onSelected: (_) => setState(() => _drafts = false)),
                ChoiceChip(
                  label: Text(draftCount > 0 ? 'Bản nháp ($draftCount)' : 'Bản nháp'),
                  selected: _drafts,
                  onSelected: (_) => setState(() => _drafts = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => LoadError(what: 'phiếu nhập kho', error: e, onRetry: () => ref.refresh(purchasesProvider.future)),
              data: (all) {
                final rows = _drafts ? all.where((p) => p['status'] == 'DRAFT').toList() : all;
                if (rows.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: _drafts ? 'Không có phiếu nháp' : 'Chưa có phiếu nhập kho',
                    message: _drafts
                        ? 'Các phiếu nhập đều đã xác nhận.'
                        : 'Mỗi lần mua thuốc, phân về, bấm "Nhập kho" để cộng vào kho.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(purchasesProvider.future),
                  child: ListView(
                    padding: pagePadding(context, top: 8, bottom: 96),
                    children: [
                      for (final p in rows) PurchaseTile(purchase: p),
                      if (!ref.watch(isGuestProvider))
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Phiếu vừa lưu lúc mất mạng sẽ hiện ở đây sau khi đồng bộ.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String purchaseTitle(Map<String, dynamic> p) => p['is_opening_balance'] == true
    ? 'Hàng có sẵn ban đầu'
    : (p['supplier_name'] as String?)?.isNotEmpty == true
    ? p['supplier_name'] as String
    : 'Nhập kho';

class PurchaseTile extends ConsumerWidget {
  const PurchaseTile({super.key, required this.purchase});
  final Map<String, dynamic> purchase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = purchase;
    final status = p['status'] as String? ?? 'DRAFT';
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      title: Row(
        children: [
          Expanded(child: Text(purchaseTitle(p), style: const TextStyle(fontWeight: FontWeight.w700))),
          if (status != 'CONFIRMED') StatusBadge(status: status),
        ],
      ),
      // Số tiền nằm ở hàng dưới để tên nhà cung cấp dùng hết bề ngang (không xuống dòng ở màn 390 điểm).
      subtitle: Row(children: [
        Expanded(
          child: Text(
            [
              formatListDate(p['purchased_on'] as String),
              if (p['on_credit'] == true) 'mua chịu',
            ].join(' · '),
          ),
        ),
        Text(formatVnd(money(p['total_vnd'])),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textPrimary)),
      ]),
      onTap: () => _open(context, ref, p),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, Map<String, dynamic> p) async {
    final farm = ref.read(currentFarmProvider);
    final repo = ref.read(inventoryRepositoryProvider);
    // Danh sách không kèm các dòng hàng: lấy chi tiết khi mở.
    Map<String, dynamic> full = p;
    try {
      full = await repo.purchase(farm.id, p['id'] as String);
    } catch (_) {}
    if (!context.mounted) return;
    final items = (full['items'] as List? ?? const []).cast<Map<String, dynamic>>();
    await showRecordSheet(
      context,
      title: purchaseTitle(full),
      status: full['status'] as String? ?? 'DRAFT',
      lines: [
        ('Ngày nhập', formatDate(full['purchased_on'] as String)),
        for (final i in items)
          (
            i['product_name'] as String? ?? '',
            // unit_price của server là giá theo đơn vị gốc (kg, g...), nên hiện thành tiền của dòng.
            '${formatQty(money(i['quantity']))} ${unitLabel(i['unit_code'] as String?)} · ${formatVnd(money(i['amount_vnd']))}',
          ),
        ('Tổng tiền', formatVnd(money(full['total_vnd']))),
        if (full['on_credit'] == true) ('Thanh toán', 'Mua chịu'),
      ],
      canManage: canConfirm(farm.role),
      draftNote: 'Phiếu nháp chưa được cộng vào kho. Kiểm tra số lượng, giá rồi bấm Xác nhận.',
      onConfirm: () async {
        await repo.confirmPurchase(farm.id, p['id'] as String);
        ref.invalidate(purchasesProvider);
        ref.invalidate(productsProvider);
      },
      onEdit: canConfirm(farm.role) ? () => context.push('/purchases/${p['id']}/edit') : null,
      onCancel: (_) async {
        await repo.cancelPurchase(farm.id, p['id'] as String);
        ref.invalidate(purchasesProvider);
        ref.invalidate(productsProvider);
      },
    );
  }
}
