import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/export/file_export.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';

/// "48.000.000" → "48 tr"; số nhỏ giữ nguyên.
String compactVnd(double v) {
  if (v.abs() >= 1e9) return '${formatNumber((v / 1e8).round() / 10)} tỷ';
  if (v.abs() >= 1e6) return '${formatNumber((v / 1e5).round() / 10)} tr';
  return formatVnd(v);
}

/// Bảng màu cho các nhóm chi phí; mỗi dòng đều có nhãn chữ nên vẫn đọc được khi in đen trắng.
const _palette = [Color(0xFFE8833A), Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF8E24AA), Color(0xFF6D4C41)];

/// WF-26 Báo cáo tài chính.
class FinanceReportScreen extends ConsumerStatefulWidget {
  const FinanceReportScreen({super.key});

  @override
  ConsumerState<FinanceReportScreen> createState() => _FinanceReportScreenState();
}

class _FinanceReportScreenState extends ConsumerState<FinanceReportScreen> {
  String? _orchardId;
  FinancePeriod _period = FinancePeriod.season;
  bool _cash = false;

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final key = (orchardId: _orchardId, period: _period.code);
    final report = _cash ? ref.watch(cashFlowProvider(key)) : ref.watch(financeReportProvider(key));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Báo cáo tài chính'),
        actions: [
          IconButton(
            tooltip: 'Xuất Excel/PDF',
            icon: const Icon(Icons.ios_share),
            onPressed: () async {
              final f = await pickExportFormat(context);
              if (f == null || !context.mounted) return;
              final farm = ref.read(currentFarmProvider);
              await downloadAndShare(
                context,
                ref,
                path: '/farms/${farm.id}/exports/finance-report',
                query: {'period': _period.code, 'orchard_id': ?_orchardId},
                format: f,
                fallbackName: 'bao-cao-tai-chinh',
              );
            },
          ),
          IconButton(
            tooltip: 'Báo cáo mở rộng',
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () => context.push('/finance/extended'),
          ),
          TextButton.icon(
            onPressed: () => context.push(_orchardId == null ? '/seasons' : '/seasons?orchard=$_orchardId'),
            icon: const Icon(Icons.timeline),
            label: const Text('Mùa vụ'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          DropdownButtonFormField<String?>(
                  isExpanded: true,
            initialValue: _orchardId,
            decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.park_outlined)),
            items: [
              const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
              for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
            ],
            onChanged: (v) => setState(() => _orchardId = v),
          ),
          const SizedBox(height: 8),
          PeriodChips(value: _period, onChanged: (p) => setState(() => _period = p)),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: OneLineLabel('Chi phí & lợi nhuận')),
              ButtonSegment(value: true, label: OneLineLabel('Dòng tiền')),
            ],
            selected: {_cash},
            onSelectionChanged: (v) => setState(() => _cash = v.first),
          ),
          const SizedBox(height: 12),
          ...report.when(
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (e, _) => [Text('$e')],
            data: (c) => c == null
                ? [const Text('Chưa có số liệu. Hãy kết nối mạng để tải báo cáo.')]
                : _cash
                ? _cashBody(context, c.value, c)
                : _body(context, c.value, c),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> r, Cached<Map<String, dynamic>> c) {
    final s = FinanceSummary.fromJson(r);
    final cats = (r['by_category'] as List? ?? []).cast<Map<String, dynamic>>();
    final byOrchard = (r['by_orchard'] as List? ?? []).cast<Map<String, dynamic>>();
    final months = (r['monthly'] as List? ?? []).cast<Map<String, dynamic>>().map(MonthPoint.fromJson).toList();
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return [
      Row(
        children: [
          _Tile('Doanh thu', s.revenue, revenueColor),
          const SizedBox(width: 8),
          _Tile('Chi phí', s.expense, expenseColor),
          const SizedBox(width: 8),
          _Tile('Lợi nhuận', s.profit, AppColors.textPrimary),
        ],
      ),
      const SizedBox(height: 4),
      StaleNote(fetchedAt: c.fetchedAt, stale: c.stale),
      if (r['allocated_vnd'] != null && money(r['allocated_vnd']) > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Chi phí gồm ${formatVnd(money(r['allocated_vnd']))} chi phí chung được phân bổ '
            '(${((r['allocation_basis'] as List?) ?? const []).join(', ').toLowerCase()}).',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ),
      const SizedBox(height: 16),
      Text('Biểu đồ tài chính', style: title),
      const SizedBox(height: 8),
      MonthBars(points: months),
      const SizedBox(height: 20),
      Text('Chi tiết theo danh mục', style: title),
      const SizedBox(height: 8),
      if (cats.isEmpty) const Text('Chưa có chi phí trong kỳ', style: TextStyle(color: AppColors.textSecondary)),
      for (var i = 0; i < cats.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 10, height: 10, color: _palette[i % _palette.length]),
                  const SizedBox(width: 8),
                  Expanded(child: Text(cats[i]['name'] as String)),
                  Text('${formatVnd(money(cats[i]['amount_vnd']))} · ${formatNumber(money(cats[i]['percent']))}%'),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: money(cats[i]['percent']) / 100,
                  minHeight: 6,
                  color: _palette[i % _palette.length],
                  backgroundColor: AppColors.textSecondary.withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
        ),
      if (byOrchard.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Theo vườn', style: title),
        const SizedBox(height: 4),
        for (final o in byOrchard)
          AppTile(
            contentPadding: EdgeInsets.zero,
            title: Text(o['name'] as String),
            subtitle: Text(
              'chi ${compactVnd(money(o['expense_vnd']))} · thu ${compactVnd(money(o['revenue_vnd']))}',
            ),
            trailing: o['orchard_id'] == null ? null : const Icon(Icons.chevron_right),
            onTap: o['orchard_id'] == null ? null : () => setState(() => _orchardId = o['orchard_id'] as String),
          ),
        const Text(
          'Chi phí của từng vườn đã gồm phần chi phí chung được phân bổ. Đổi cách chia ở Cài đặt.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
      if (s.stockPurchase != null) ...[
        const Divider(height: 32),
        AppTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Mua vật tư nhập kho ${formatVnd(s.stockPurchase!)}'),
          subtitle: const Text('Không tính vào chi phí. Chi phí vật tư ghi nhận khi xuất dùng.'),
          trailing: const Text('Kho >', style: TextStyle(color: AppColors.primary)),
          onTap: () => context.push('/stock'),
        ),
      ],
    ];
  }
}

extension on _FinanceReportScreenState {
  List<Widget> _cashBody(BuildContext context, Map<String, dynamic> r, Cached<Map<String, dynamic>> c) {
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final ins = (r['in'] as List? ?? []).cast<Map<String, dynamic>>();
    final outs = (r['out'] as List? ?? []).cast<Map<String, dynamic>>();
    final months = (r['monthly'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map((m) => MonthPoint(m['month'] as String, money(m['out_vnd']), money(m['in_vnd'])))
        .toList();
    Widget line(Map<String, dynamic> i) => ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(i['name'] as String),
      trailing: Text('${formatVnd(money(i['amount_vnd']))} · ${formatNumber(money(i['percent']))}%'),
    );
    return [
      Row(
        children: [
          _Tile('Thực thu', money(r['in_vnd']), revenueColor),
          const SizedBox(width: 8),
          _Tile('Thực chi', money(r['out_vnd']), expenseColor),
          const SizedBox(width: 8),
          _Tile('Chênh lệch', money(r['net_vnd']), AppColors.textPrimary),
        ],
      ),
      const SizedBox(height: 4),
      StaleNote(fetchedAt: c.fetchedAt, stale: c.stale),
      const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text(
          'Theo ngày thanh toán, gồm cả tiền mua vật tư nhập kho. Vật tư xuất dùng không tính vì tiền đã chi lúc mua.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ),
      const SizedBox(height: 16),
      Text('Theo tháng', style: title),
      const SizedBox(height: 8),
      MonthBars(points: months, expenseLabel: 'Thực chi', revenueLabel: 'Thực thu'),
      const SizedBox(height: 16),
      Text('Tiền vào', style: title),
      if (ins.isEmpty) const Text('Chưa có khoản thu trong kỳ', style: TextStyle(color: AppColors.textSecondary)),
      ...ins.map(line),
      const SizedBox(height: 12),
      Text('Tiền ra', style: title),
      if (outs.isEmpty) const Text('Chưa có khoản chi trong kỳ', style: TextStyle(color: AppColors.textSecondary)),
      ...outs.map(line),
      if (money(r['receivable_vnd']) > 0 || money(r['payable_vnd']) > 0) ...[
        const Divider(height: 32),
        if (money(r['receivable_vnd']) > 0)
          Text(
            'Còn phải thu từ các phiếu bán: ${formatVnd(money(r['receivable_vnd']))}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        if (money(r['payable_vnd']) > 0)
          Text(
            'Còn phải trả nhà cung cấp: ${formatVnd(money(r['payable_vnd']))}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        TextButton(onPressed: () => context.push('/ledgers'), child: const Text('Xem sổ công nợ')),
      ],
    ];
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(
                compactVnd(value),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
