import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/record_sheet.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../../core/util/vnd_input_formatter.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/domain/finance.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../finance/presentation/transaction_form_screen.dart' show parseVndInput;
import '../../orchard/presentation/orchard_card.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/controller_scope.dart';
import '../../../core/widgets/page_width.dart';

/// Chi tiết phiếu bán: dòng hàng, các lần thu hoạch, thanh toán và số còn phải thu (WF-23).
class SaleDetailScreen extends ConsumerWidget {
  const SaleDetailScreen({super.key, required this.saleId});
  final String saleId;

  Future<void> _addPayment(BuildContext context, WidgetRef ref, double remaining) async {
    final amount = TextEditingController(text: remaining > 0 ? formatVndInput(remaining) : '');
    var date = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ControllerScope(controllers: [amount], child: StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          scrollable: true,
          title: const Text('Ghi thanh toán'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: const [VndInputFormatter()],
                decoration: const InputDecoration(labelText: 'Số tiền', suffixText: 'đ'),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setLocal(() => date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Ngày nhận'),
                  child: Text(formatDate(isoDate(date))),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(style: dialogButtonStyle, onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
          ],
        ),
      )),
    );
    final v = parseVndInput(amount.text);
    if (ok != true || v == null) return;
    if (remaining > 0 && v > remaining && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Số tiền lớn hơn số còn phải thu')));
      return;
    }
    final farm = ref.read(currentFarmProvider);
    await ref.read(financeRepositoryProvider).addPayment(farm.id, saleId, amount: v, paidOn: isoDate(date));
  }

  Future<void> _deletePayment(BuildContext context, WidgetRef ref, Map p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lần thanh toán này?'),
        content: Text(
          '${formatDate(p['paid_on'] as String)} · ${formatVnd(money(p['amount_vnd']))}. '
          'Số còn phải thu sẽ tăng lại tương ứng.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Không')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final farm = ref.read(currentFarmProvider);
    await ref.read(financeRepositoryProvider).deleteSalePayment(farm.id, saleId, p['id'] as String);
    if (context.mounted) showSnack(context, 'Đã xóa lần thanh toán', success: true);
  }

  /// Phiếu thuộc mùa vụ đã chốt thì báo lý do và không cho sửa.
  Future<bool> _seasonOpen(BuildContext context, WidgetRef ref, String? orchardId, String date) async {
    try {
      await ensureSeasonOpen(ref, [?orchardId], date);
      return true;
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message);
      return false;
    }
  }

  Future<void> _cancelSale(BuildContext context, WidgetRef ref, {required bool isDraft, required bool hasPayments}) async {
    if (hasPayments) {
      // Server không cho hủy phiếu đã nhận tiền: xóa các lần thanh toán trước.
      showSnack(context, 'Phiếu đã có thanh toán. Chạm vào từng lần thanh toán để xóa trước khi hủy phiếu.');
      return;
    }
    final reason = await askCancelReason(context, needReason: !isDraft);
    if (reason == null) return;
    final farm = ref.read(currentFarmProvider);
    await ref.read(financeRepositoryProvider).cancelSale(farm.id, saleId, reason: reason);
    if (context.mounted) showSnack(context, isDraft ? 'Đã xóa phiếu nháp' : 'Đã hủy phiếu bán', success: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(currentFarmProvider);
    final rec = ref.watch(ledgerRecordProvider(saleId)).value;
    final grades = {
      for (final g in ref.watch(catalogKindProvider('harvest_grade')).value ?? const <CatalogEntry>[]) g.id: g.name,
    };
    if (rec == null) {
      return Scaffold(appBar: AppBar(title: const Text('Phiếu bán')), body: const Center(child: Text('Không tìm thấy phiếu bán')));
    }
    final d = decodeData(rec.data);
    final total = money(rec.amount);
    final payments = (d['payments'] as List? ?? const []).cast<Map>();
    final paid = payments.fold<double>(0, (s, p) => s + money(p['amount_vnd']));
    final remaining = total - paid;
    final items = (d['items'] as List? ?? const []).cast<Map>();
    final harvests = (d['harvests'] as List? ?? const []).cast<Map>();
    final state = SyncState.fromCode(rec.syncState);
    final confirmAllowed = canConfirm(farm.role);
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

    return Scaffold(
      appBar: AppBar(title: const Text('Phiếu bán')),
      body: ListView(
        padding: pagePadding(context, top: 8, bottom: 32),
        children: [
          Text(rec.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text([formatDate(rec.occurredOn), if (rec.subtitle.isNotEmpty) rec.subtitle].join(' · ')),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Nhãn trạng thái, không dùng Chip vì Chip có viền trông như nút bấm được.
              StatusBadge(status: rec.status),
              if (state != SyncState.synced) PendingSyncLabel(state: state),
            ],
          ),
          const SizedBox(height: 12),
          if (d['sale_type'] == 'LUMP_SUM')
            const Text('Bán bao vườn (trọn gói)')
          else
            for (final it in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${it['grade_name'] ?? grades[it['grade_id']] ?? 'Loại'}  ${formatQty(money(it['weight_kg']))} kg × ${formatVnd(money(it['unit_price_vnd']))}',
                      ),
                    ),
                    Text(formatVnd(money(it['amount_vnd']))),
                  ],
                ),
              ),
          const Divider(),
          Row(
            children: [
              const Expanded(child: Text('Tổng giá trị', style: TextStyle(fontWeight: FontWeight.w800))),
              Text(formatVnd(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ],
          ),
          if (harvests.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Thu hoạch', style: title),
            for (final h in harvests)
              Text('${formatDate(h['harvested_on'] as String)} · ${h['orchard_name']} · ${formatQty(money(h['total_kg']))} kg'),
          ],
          const SizedBox(height: 16),
          Text('Thanh toán', style: title),
          if (confirmAllowed && payments.isNotEmpty && rec.status != 'CANCELLED')
            const Text('Chạm vào một lần thanh toán để xóa nếu ghi nhầm.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          if (payments.isEmpty) const Text('Chưa có thanh toán', style: TextStyle(color: AppColors.textSecondary)),
          for (final p in payments)
            InkWell(
              onTap: confirmAllowed && rec.status != 'CANCELLED' && p['id'] is String
                  ? () => _deletePayment(context, ref, p)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('${formatDate(p['paid_on'] as String)} ${p['is_deposit'] == true ? 'Tiền cọc' : 'Thanh toán'}'),
                    ),
                    Text(formatVnd(money(p['amount_vnd']))),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Expanded(child: Text('Còn phải thu', style: TextStyle(fontWeight: FontWeight.w700))),
              Text(
                formatVnd(remaining),
                style: TextStyle(fontWeight: FontWeight.w800, color: remaining > 0 ? AppColors.warningText : AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (confirmAllowed && rec.status != 'CANCELLED')
            OutlinedButton.icon(
              onPressed: () => _addPayment(context, ref, remaining),
              icon: const Icon(Icons.add),
              label: const Text('Ghi thanh toán'),
            ),
          if (confirmAllowed && rec.status == 'DRAFT') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/sales/$saleId/edit'),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Sửa phiếu nháp'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: total <= 0
                  ? null
                  : () async {
                      if (!await _seasonOpen(context, ref, rec.orchardId, rec.occurredOn)) return;
                      await ref.read(financeRepositoryProvider).confirmSale(farm.id, saleId);
                    },
              child: const Text('Xác nhận phiếu bán'),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Phiếu nháp chưa được tính vào doanh thu.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ],
          if (d['notes'] is String) Text(d['notes'] as String),
          if (confirmAllowed && rec.status != 'CANCELLED') ...[
            const SizedBox(height: 24),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size.fromHeight(48)),
              onPressed: () async {
                if (rec.status == 'CONFIRMED' && !await _seasonOpen(context, ref, rec.orchardId, rec.occurredOn)) return;
                if (!context.mounted) return;
                await _cancelSale(context, ref, isDraft: rec.status == 'DRAFT', hasPayments: payments.isNotEmpty);
              },
              icon: const Icon(Icons.delete_outline),
              label: Text(rec.status == 'DRAFT' ? 'Xóa phiếu nháp' : 'Hủy phiếu bán này'),
            ),
          ],
        ],
      ),
    );
  }
}

