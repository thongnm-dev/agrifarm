import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/database/app_database.dart' as db;
import '../../../core/sync/sync_state.dart';
import '../../../core/util/formatters.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../orchard/presentation/orchard_card.dart';
import '../domain/finance.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import 'charts.dart' show BarGroupSemantics, BarAxisFrame, niceCeil;
import '../../../core/widgets/page_width.dart';

/// Màu theo layout: chi phí cam, doanh thu xanh (WF-02).
const expenseColor = AppColors.chartCost;
const revenueColor = AppColors.primary;

/// Ghi chú khi đang xem bản lưu trên máy (mất mạng).
class StaleNote extends ConsumerWidget {
  const StaleNote({super.key, required this.fetchedAt, required this.stale});
  final DateTime fetchedAt;
  final bool stale;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Text(
    stale
        ? 'Đang offline · số liệu cập nhật lúc ${DateFormat('HH:mm dd/MM').format(fetchedAt)}'
        : ref.watch(isGuestProvider)
            ? 'Chỉ gồm bản ghi đã xác nhận trên máy này'
            : 'Chỉ gồm bản ghi đã xác nhận và đã đồng bộ',
    style: TextStyle(color: stale ? AppColors.warningText : AppColors.textSecondary, fontSize: AppText.caption),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false, this.indent = false, this.color});
  final String label;
  final double value;
  final bool bold;
  final bool indent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? AppText.titleSmall : AppText.body, color: color);
    return Padding(
      padding: EdgeInsets.only(left: indent ? 12 : 0, top: 3, bottom: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(indent ? '· $label' : label, style: style.copyWith(color: indent ? AppColors.textSecondary : null)),
          ),
          Text(formatVnd(value), style: style),
        ],
      ),
    );
  }
}

/// Khối Tổng thu / Tổng chi (chi tiết) / Lợi nhuận của WF-10, dùng cả ở Tổng quan.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.data, this.detailed = true, this.onStock, this.draftCount = 0, this.onDrafts});

  /// Bản nháp chưa tính vào tổng (đếm trên máy, khớp với màn Bản nháp).
  final int draftCount;
  final Cached<FinanceSummary> data;
  final bool detailed;
  final VoidCallback? onStock;
  final VoidCallback? onDrafts;

  @override
  Widget build(BuildContext context) {
    final s = data.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'THU CHI · ${s.label.toUpperCase()}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary, fontSize: AppText.caption),
            ),
            const SizedBox(height: 6),
            _Row('Tổng thu', s.revenue, bold: true, color: revenueColor),
            _Row('Tổng chi', s.expense, bold: true, color: AppColors.costText),
            if (detailed) ...[
              _Row('Vật tư đã dùng', s.material, indent: true),
              _Row('Nhân công', s.labor, indent: true),
              _Row('Chi phí khác', s.other, indent: true),
            ],
            const Divider(height: 14),
            _Row('Lợi nhuận', s.profit, bold: true),
            StaleNote(fetchedAt: data.fetchedAt, stale: data.stale),
            if (s.stockPurchase != null) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: onStock,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Mua vật tư nhập kho ${formatVnd(s.stockPurchase!)}\n(không tính vào Tổng chi)',
                        style: const TextStyle(fontSize: AppText.caption),
                      ),
                    ),
                    if (onStock != null) const ToStockLabel(),
                  ],
                ),
              ),
            ],
            if (draftCount > 0) ...[
              const SizedBox(height: 6),
              InkWell(
                onTap: onDrafts,
                child: Row(
                  children: [
                    const Icon(Icons.edit_note, color: AppColors.warning, size: 20),
                    const SizedBox(width: 6),
                    Expanded(child: Text('$draftCount bản nháp chưa xác nhận')),
                    if (onDrafts != null) const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Biểu đồ cột theo tháng: chi phí (cam) và doanh thu (xanh). Chạm cột để xem số chính xác.
class MonthBars extends StatefulWidget {
  const MonthBars({super.key, required this.points, this.expenseLabel = 'Chi phí (đã dùng)', this.revenueLabel = 'Doanh thu'});
  final List<MonthPoint> points;
  final String expenseLabel;
  final String revenueLabel;

  @override
  State<MonthBars> createState() => _MonthBarsState();
}

class _MonthBarsState extends State<MonthBars> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    if (pts.isEmpty) return const SizedBox.shrink();
    double maxOf(double Function(MonthPoint) f) => pts.fold<double>(0, (m, p) => f(p) > m ? f(p) : m);
    final maxE = maxOf((p) => p.expense);
    final maxR = maxOf((p) => p.revenue);
    // Không vẽ trục 0–1 rỗng: người dùng tưởng biểu đồ bị lỗi.
    if (maxE <= 0 && maxR <= 0) {
      return const Text('Chưa có thu chi trong thời gian này.', style: TextStyle(color: AppColors.textSecondary));
    }
    // Doanh thu mùa thu hoạch gấp nhiều lần chi phí: chung một thang thì cột chi gần như không thấy,
    // nên tách hai biểu đồ, mỗi biểu đồ một thang riêng.
    final split = maxE > 0 && maxR > maxE * 4;
    final sel = _selected == null ? null : pts[_selected!];
    const subtitle = TextStyle(fontSize: AppText.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (split) ...[
          Text(widget.expenseLabel, style: subtitle),
          const SizedBox(height: 4),
          _chart(pts, [((p) => p.expense, expenseColor)], maxE),
          const SizedBox(height: 12),
          Text(widget.revenueLabel, style: subtitle),
          const SizedBox(height: 4),
          _chart(pts, [((p) => p.revenue, revenueColor)], maxR),
        ] else
          _chart(pts, [((p) => p.expense, expenseColor), ((p) => p.revenue, revenueColor)], maxE > maxR ? maxE : maxR),
        const SizedBox(height: 6),
        if (sel != null)
          Text(
            '${sel.shortLabel}/${sel.month.split('-').first}: chi ${formatVnd(sel.expense)} · thu ${formatVnd(sel.revenue)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          )
        else if (split)
          const Text('Chạm vào một tháng để xem số tiền.', style: AppText.muted)
        else
          // Wrap: chữ lớn trên màn hẹp thì chú thích xuống dòng thay vì tràn.
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Legend(color: expenseColor, label: widget.expenseLabel),
              _Legend(color: revenueColor, label: widget.revenueLabel),
            ],
          ),
      ],
    );
  }

  Widget _chart(List<MonthPoint> pts, List<(double Function(MonthPoint), Color)> series, double maxV) {
    final axisMax = niceCeil(maxV);
    const h = 120.0;
    double bar(double v) => (v / axisMax * h).clamp(v > 0 ? 2 : 0, h);
    final width = series.length == 1 ? 14.0 : 9.0;
    return BarAxisFrame(
      axisMax: axisMax,
      barHeight: h,
      labelHeight: 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < pts.length; i++)
            Expanded(
              child: BarGroupSemantics(
                label: 'Tháng ${int.parse(pts[i].month.split('-').last)}: '
                    '${[for (final s in series) '${s.$2 == expenseColor ? widget.expenseLabel : widget.revenueLabel} ${formatVnd(s.$1(pts[i]))}'].join(', ')}',
                selected: _selected == i,
                onTap: () => setState(() => _selected = _selected == i ? null : i),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var k = 0; k < series.length; k++) ...[
                          if (k > 0) const SizedBox(width: 2),
                          Container(width: width, height: bar(series[k].$1(pts[i])), color: series[k].$2),
                        ],
                      ],
                    ),
                    // Một dòng, thu nhỏ khi cột hẹp (12 tháng trên màn nhỏ).
                    SizedBox(
                      height: 22,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            pts[i].shortLabel,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: AppText.chart,
                              fontWeight: _selected == i ? FontWeight.w800 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 10, height: 10, color: color),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: AppText.chart)),
    ],
  );
}

/// Một dòng chứng từ: khoản thu/chi, phiếu bán, thu hoạch.
class LedgerTile extends StatelessWidget {
  const LedgerTile({super.key, required this.record, this.onTap, this.showMoney = true, this.showOrchard = true});
  final db.LedgerRecord record;
  final VoidCallback? onTap;
  final bool showMoney;

  /// false khi đang ở trong một vườn: tên vườn lặp lại trên mọi dòng là thừa.
  final bool showOrchard;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final isIn = r.direction == 'IN';
    final icon = switch (r.kind) {
      'harvest' => Icons.agriculture,
      'sale' => Icons.storefront,
      _ => isIn ? Icons.south_west : Icons.north_east,
    };
    final state = SyncState.fromCode(r.syncState);
    final amount = r.amount == null ? null : money(r.amount);
    final harvestByOrchard = r.kind == 'harvest' && r.subtitle.isNotEmpty && !(showMoney && amount != null);
    final Widget? trailing = showMoney && amount != null
        ? Text(
            '${isIn ? '+' : '-'}${formatVnd(amount)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: isIn ? revenueColor : null),
          )
        : (r.quantity != null
            ? Text('${formatQty(money(r.quantity))}\u00A0kg', style: const TextStyle(fontWeight: FontWeight.w700))
            : null);
    // Phiếu bán có tên dài ("Bán 1.200 kg cho Chú Tư (thương lái)"), và chữ lớn thì số tiền ép tên thành cột hẹp:
    // đưa số tiền xuống dòng ngày. Các dòng khác giữ số tiền cạnh tên.
    final below = trailing != null && (r.kind == 'sale' || isLargeText(context));
    final place = showOrchard && !harvestByOrchard && r.subtitle.isNotEmpty ? r.subtitle : null;
    final title = !harvestByOrchard ? r.title : showOrchard ? r.subtitle : 'Thu hoạch';
    return AppTile(
      margin: const EdgeInsets.only(bottom: 8),
      cardWhenStatic: true,
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: (r.kind == 'harvest' ? AppColors.primary : (isIn ? revenueColor : expenseColor)).withValues(
          alpha: 0.12,
        ),
        child: Icon(icon, color: r.kind == 'harvest' ? AppColors.primary : (isIn ? revenueColor : expenseColor)),
      ),
      // Số tiền/kg nằm cùng hàng với tên, phần ngày · vườn bên dưới dùng hết bề ngang (màn 390 điểm
      // trước đây bị cột số tiền ép tên và "Chung trang trại" xuống 2–3 dòng).
      // Thu hoạch: số kg đã nằm bên phải, nên dòng chính là tên vườn thay vì "Thu hoạch 600 kg".
      title: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis)),
        if (trailing != null && !below) ...[const SizedBox(width: 8), trailing],
      ]),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text([formatListDate(r.occurredOn), ?place].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
          if (below)
            DefaultTextStyle.merge(style: const TextStyle(fontSize: AppText.body, color: AppColors.textPrimary), child: trailing),
          if (r.status == 'DRAFT')
            const Text('Nháp · chưa tính vào tổng', style: TextStyle(color: AppColors.warningText, fontSize: AppText.caption)),
          if (state != SyncState.synced) PendingSyncLabel(state: state),
        ],
      ),
    );
  }
}

/// Lối sang màn Kho ở cuối một dòng.
class ToStockLabel extends StatelessWidget {
  const ToStockLabel({super.key});

  @override
  Widget build(BuildContext context) => const Row(mainAxisSize: MainAxisSize.min, children: [
    Text('Kho', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
    Icon(Icons.chevron_right, size: 18, color: AppColors.primary),
  ]);
}

/// Chọn kỳ: Mùa vụ / Tháng này / Quý này / Năm nay.
class PeriodChips extends StatelessWidget {
  const PeriodChips({super.key, required this.value, required this.onChanged});
  final FinancePeriod value;
  final ValueChanged<FinancePeriod> onChanged;

  @override
  // Một hàng trượt ngang; mép mờ báo còn lựa chọn phía sau.
  Widget build(BuildContext context) => ChipScrollRow(
    children: [
      for (final p in FinancePeriod.values)
        ChoiceChip(label: Text(p.label), selected: value == p, onSelected: (_) => onChanged(p)),
    ],
  );
}
