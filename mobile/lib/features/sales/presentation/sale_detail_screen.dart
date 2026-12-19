import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

/// Chi tiết phiếu bán: dòng hàng, các lần thu hoạch, thanh toán và số còn phải thu (WF-23).
class SaleDetailScreen extends ConsumerWidget {
  const SaleDetailScreen({super.key, required this.saleId});
  final String saleId;

  Future<void> _addPayment(BuildContext context, WidgetRef ref, double remaining) async {
    final amount = TextEditingController(text: remaining > 0 ? formatVndInput(remaining) : '');
    var date = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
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
      ),
    );
    final v = parseVndInput(amount.text);
    amount.dispose();
    if (ok != true || v == null) return;
    if (remaining > 0 && v > remaining && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Số tiền lớn hơn số còn phải thu')));
      return;
    }
    final farm = ref.read(currentFarmProvider);
    await ref.read(financeRepositoryProvider).addPayment(farm.id, saleId, amount: v, paidOn: isoDate(date));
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
          if (payments.isEmpty) const Text('Chưa có thanh toán', style: TextStyle(color: AppColors.textSecondary)),
          for (final p in payments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${formatDate(p['paid_on'] as String)} ${p['is_deposit'] == true ? 'Tiền cọc' : 'Thanh toán'}'),
                  ),
                  Text(formatVnd(money(p['amount_vnd']))),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Expanded(child: Text('Còn phải thu', style: TextStyle(fontWeight: FontWeight.w700))),
              Text(
                formatVnd(remaining),
                style: TextStyle(fontWeight: FontWeight.w800, color: remaining > 0 ? AppColors.warning : AppColors.primary),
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
            FilledButton(
              onPressed: total <= 0 ? null : () => ref.read(financeRepositoryProvider).confirmSale(farm.id, saleId),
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
        ],
      ),
    );
  }
}

