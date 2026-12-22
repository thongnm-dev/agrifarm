import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/soft_widgets.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../guest/presentation/account_required.dart';
import '../../guest/presentation/guest_providers.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'charts.dart' show axisLabel;
import 'finance_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

/// "48.000.000" → "48 tr", "566.666" → "0,6 tr"; dưới 100 nghìn giữ nguyên.
/// Từ 100 nghìn đã đổi sang "tr" để các dòng cạnh nhau (vd. lợi nhuận/ha các vườn) cùng một đơn vị.
String compactVnd(double v) {
  if (v.abs() >= 1e9) return '${formatNumber((v / 1e8).round() / 10)} tỷ';
  if (v.abs() >= 1e5) return '${formatNumber((v / 1e5).round() / 10)} tr';
  return formatVnd(v);
}

/// Bảng màu cho các nhóm chi phí; mỗi dòng đều có nhãn chữ nên vẫn đọc được khi in đen trắng.
const _palette = [Color(0xFFE8833A), Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF8E24AA), Color(0xFF6D4C41)];

/// WF-26 Báo cáo tài chính: tab "Tổng hợp" của màn Báo cáo ([ReportsScreen]).
/// Vườn và kỳ do màn cha chọn; bấm một vườn trong mục "Theo vườn" thì báo lên màn cha.
class FinanceReportBody extends ConsumerStatefulWidget {
  const FinanceReportBody({super.key, this.orchardId, required this.period, required this.onOrchardSelected});
  final String? orchardId;
  final FinancePeriod period;
  final ValueChanged<String> onOrchardSelected;

  @override
  ConsumerState<FinanceReportBody> createState() => _FinanceReportBodyState();
}

class _FinanceReportBodyState extends ConsumerState<FinanceReportBody> {
  bool _cash = false;

  @override
  Widget build(BuildContext context) {
    final key = (orchardId: widget.orchardId, period: widget.period.code);
    // Dòng tiền do máy chủ tính (theo ngày thanh toán, công nợ).
    final cashLocked = _cash && ref.watch(isGuestProvider);
    final report = _cash ? ref.watch(cashFlowProvider(key)) : ref.watch(financeReportProvider(key));
    Widget failed(Object? e) => LoadError(
      what: 'báo cáo',
      error: e,
      onRetry: () => _cash ? ref.refresh(cashFlowProvider(key).future) : ref.refresh(financeReportProvider(key).future),
      compact: true,
    );
    return ListView(
      padding: pagePadding(context, top: 8, bottom: 32),
      children: [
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
        if (cashLocked)
          const AccountRequiredView(feature: 'Dòng tiền')
        else
        ...report.when(
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (e, _) => [failed(e)],
          data: (c) => c == null
              ? [failed(null)]
              : _cash
              ? _cashBody(context, c.value, c)
              : _body(context, c.value, c),
        ),
      ],
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> r, Cached<Map<String, dynamic>> c) {
    final s = FinanceSummary.fromJson(r);
    final cats = (r['by_category'] as List? ?? []).cast<Map<String, dynamic>>();
    final byOrchard = (r['by_orchard'] as List? ?? []).cast<Map<String, dynamic>>();
    final months = (r['monthly'] as List? ?? []).cast<Map<String, dynamic>>().map(MonthPoint.fromJson).toList();
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return [
      // Ba thẻ màu như mockup: doanh thu nền xanh nhạt, chi phí nền hồng nhạt.
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Tile('Doanh thu', s.revenue, revenueColor, Icons.savings_outlined, AppColors.greenSoft),
            const SizedBox(width: 8),
            _Tile('Chi phí', s.expense, AppColors.costText, Icons.account_balance_wallet_outlined, AppColors.redSoft),
            const SizedBox(width: 8),
            _Tile('Lợi nhuận', s.profit, s.profit < 0 ? AppColors.error : AppColors.primaryDark, Icons.trending_up, AppColors.greenSoft),
          ],
        ),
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
      SoftCard(child: _chart(months)),
      const SizedBox(height: 20),
      Text('Chi tiết theo danh mục', style: title),
      const SizedBox(height: 8),
      if (cats.isEmpty) const Text('Chưa có chi phí trong kỳ', style: TextStyle(color: AppColors.textSecondary)),
      if (cats.isNotEmpty)
        SoftCard(
          child: Row(children: [
            DonutChart(
              values: [for (final c in cats) money(c['amount_vnd'])],
              colors: _palette,
              size: 120,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(children: [
                for (var i = 0; i < cats.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: _palette[i % _palette.length], shape: BoxShape.circle),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(cats[i]['name'] as String, style: const TextStyle(fontSize: 14)),
                          Text(formatVnd(money(cats[i]['amount_vnd'])),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ]),
                      ),
                      Text('${formatNumber(money(cats[i]['percent']))}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
            ),
          ]),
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
            onTap: o['orchard_id'] == null ? null : () => widget.onOrchardSelected(o['orchard_id'] as String),
          ),
        Text(
          'Chi phí của từng vườn đã gồm phần chi phí chung được phân bổ.'
          '${ref.watch(isGuestProvider) ? '' : ' Đổi cách chia ở Cài đặt.'}',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
      if (s.stockPurchase != null) ...[
        const Divider(height: 32),
        AppTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Mua vật tư nhập kho ${formatVnd(s.stockPurchase!)}'),
          subtitle: const Text('Không tính vào chi phí. Chi phí vật tư ghi nhận khi xuất dùng.'),
          trailing: const ToStockLabel(),
          onTap: () => context.push('/stock'),
        ),
      ],
    ];
  }
}

extension on _FinanceReportBodyState {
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
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Tile('Thực thu', money(r['in_vnd']), revenueColor, Icons.south_west, AppColors.greenSoft),
            const SizedBox(width: 8),
            _Tile('Thực chi', money(r['out_vnd']), AppColors.costText, Icons.north_east, AppColors.redSoft),
            const SizedBox(width: 8),
            _Tile('Chênh lệch', money(r['net_vnd']), AppColors.primaryDark, Icons.balance, AppColors.greenSoft),
          ],
        ),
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

/// Biểu đồ đường doanh thu và chi phí theo tháng (mockup). Khi doanh thu mùa thu hoạch gấp nhiều lần
/// chi phí, chung một thang thì đường chi phí nằm sát đáy, nên dùng hai biểu đồ cột tách thang.
Widget _chart(List<MonthPoint> months) {
  if (months.isEmpty) return const Text('Chưa có số liệu theo tháng', style: TextStyle(color: AppColors.textSecondary));
  double maxOf(double Function(MonthPoint) f) => months.fold<double>(0, (m, p) => f(p) > m ? f(p) : m);
  final maxE = maxOf((p) => p.expense);
  final maxR = maxOf((p) => p.revenue);
  if (months.length < 2 || (maxE > 0 && maxR > maxE * 4)) return MonthBars(points: months);
  return LineChart(
    labels: [for (final m in months) m.shortLabel],
    series: [
      LineSeries('Doanh thu', [for (final m in months) m.revenue], revenueColor),
      LineSeries('Chi phí', [for (final m in months) m.expense], expenseColor),
    ],
    axisLabel: axisLabel,
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.color, this.icon, this.background);
  final String label;
  final double value;
  final Color color;
  final IconData icon;
  final Color background;

  @override
  Widget build(BuildContext context) => Expanded(
    child: SoftCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(12),
      color: background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              compactVnd(value),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: color),
            ),
          ),
        ],
      ),
    ),
  );
}
