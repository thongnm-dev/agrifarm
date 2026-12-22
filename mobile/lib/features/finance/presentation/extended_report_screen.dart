import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/chip_scroll_row.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../domain/finance.dart';
import 'charts.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';
import 'report_screen.dart' show compactVnd;
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/empty_state.dart';

List<Map<String, dynamic>> _list(Object? v) => (v as List? ?? const []).cast<Map<String, dynamic>>();

/// Giá trị có thể trống (không đủ dữ liệu để tính) → "—".
String _opt(Object? v, String Function(double) fmt) => v == null ? '—' : fmt(money(v));

/// Báo cáo chi tiết (trước đây "Báo cáo mở rộng"): so sánh các vườn, vật tư đã dùng, nhân công, bán hàng.
/// Là một tab của màn Báo cáo ([ReportsScreen]); chọn mục bằng chip thay vì tab lồng trong tab.
class ExtendedReportBody extends StatefulWidget {
  const ExtendedReportBody({super.key, this.orchardId, required this.period});
  final String? orchardId;
  final FinancePeriod period;

  @override
  State<ExtendedReportBody> createState() => _ExtendedReportBodyState();
}

class _ExtendedReportBodyState extends State<ExtendedReportBody> {
  static const _sections = ['Theo vườn', 'Vật tư', 'Nhân công', 'Bán hàng'];
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    final orchardId = widget.orchardId;
    return Column(
      children: [
        Padding(
          padding: pagePadding(context, top: 8, bottom: 0),
          // Hàng chip trượt ngang như các bộ lọc khác: 4 ô chia đều bị thu nhỏ chữ không đều
          // ("Theo vườn" nhỏ hơn "Vật tư") khi chữ hệ thống lớn.
          child: ChipScrollRow(
            children: [
              for (var i = 0; i < _sections.length; i++)
                ChoiceChip(
                  label: Text(_sections[i]),
                  selected: _section == i,
                  onSelected: (_) => setState(() => _section = i),
                ),
            ],
          ),
        ),
        Expanded(
          child: switch (_section) {
            0 => _ReportTab(kind: 'orchards', orchardId: null, period: period, builder: _orchardsBody),
            1 => _ReportTab(kind: 'materials', orchardId: orchardId, period: period, builder: _materialsBody),
            2 => _ReportTab(kind: 'labor', orchardId: orchardId, period: period, builder: _laborBody),
            _ => _ReportTab(kind: 'sales', orchardId: orchardId, period: period, builder: _salesBody),
          },
        ),
      ],
    );
  }
}

class _ReportTab extends ConsumerWidget {
  const _ReportTab({required this.kind, required this.orchardId, required this.period, required this.builder});
  final String kind;
  final String? orchardId;
  final FinancePeriod period;
  final List<Widget> Function(BuildContext, Map<String, dynamic>) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(extendedReportProvider((kind: kind, orchardId: orchardId, period: period.code)));
    return ListView(
      padding: pagePadding(context, top: 12, bottom: 32),
      children: r.when(
        loading: () => [const Center(child: CircularProgressIndicator())],
        error: (e, _) => [LoadError(what: 'báo cáo', error: e, onRetry: () => ref.refresh(extendedReportProvider((kind: kind, orchardId: orchardId, period: period.code)).future), compact: true)],
        data: (c) => c == null
            ? [LoadError(what: 'báo cáo', error: null, onRetry: () => ref.refresh(extendedReportProvider((kind: kind, orchardId: orchardId, period: period.code)).future), compact: true)]
            : [StaleNote(fetchedAt: c.fetchedAt, stale: c.stale), ...builder(context, c.value)],
      ),
    );
  }
}

TextStyle? _title(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

const _muted = TextStyle(color: AppColors.textSecondary, fontSize: 12);

Widget _kv(String k, String v) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 2),
  child: Row(
    children: [
      Expanded(
        child: Text(k, style: const TextStyle(color: AppColors.textSecondary)),
      ),
      Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  ),
);

Widget _group(Map<String, dynamic> g, String Function(Map<String, dynamic>) subtitle, {String? trailing}) => ListTile(
  dense: true,
  contentPadding: EdgeInsets.zero,
  title: Text(g['name'] as String),
  subtitle: Text(subtitle(g)),
  trailing: Text(trailing ?? formatVnd(money(g['amount_vnd'])), style: const TextStyle(fontWeight: FontWeight.w600)),
);

List<Widget> _orchardsBody(BuildContext context, Map<String, dynamic> r) {
  final items = _list(r['items']);
  final total = r['total'] as Map<String, dynamic>?;
  if (items.isEmpty) {
    return const [
      EmptyState(
        icon: Icons.park_outlined,
        title: 'Chưa có vườn nào',
        message: 'Thêm vườn rồi ghi chi phí, thu hoạch để xem báo cáo theo từng vườn.',
      ),
    ];
  }
  Widget card(Map<String, dynamic> o, {bool bold = false}) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(o['name'] as String, style: _title(context)),
          Text(
            '${_opt(o['area_ha'], (v) => '${formatNumber(v)} ha')} · ${o['bearing_trees'] ?? 0} cây cho trái'
            '${o['period_label'] == null || o['period_label'] == '' ? '' : ' · ${o['period_label']}'}',
            style: _muted,
          ),
          const SizedBox(height: 6),
          _kv('Doanh thu', formatVnd(money(o['revenue_vnd']))),
          _kv('Chi phí', formatVnd(money(o['expense_vnd']))),
          _kv('Lợi nhuận', formatVnd(money(o['profit_vnd']))),
          _kv('Lợi nhuận/ha', _opt(o['profit_per_ha'], compactVnd)),
          _kv('Sản lượng', '${formatQty(money(o['yield_kg']))} kg'),
          _kv('Năng suất', _opt(o['kg_per_tree'], (v) => '${formatNumber(v)} kg/cây')),
          _kv('Giá thành', _opt(o['cost_per_kg'], (v) => '${formatVnd(v)}/kg')),
        ],
      ),
    ),
  );
  return [
    const Text(
      'Xếp theo lợi nhuận trên mỗi ha, cao nhất trước. Chi phí đã gồm phần chi phí chung được phân bổ.',
      style: _muted,
    ),
    const SizedBox(height: 12),
    Text('Lợi nhuận trên mỗi ha', style: _title(context)),
    const SizedBox(height: 6),
    HBarChart(
      items: [
        for (final o in items)
          if (o['profit_per_ha'] != null)
            BarItem(o['name'] as String, money(o['profit_per_ha']), compactVnd(money(o['profit_per_ha']))),
      ],
    ),
    const SizedBox(height: 12),
    Text('Giá thành mỗi kg', style: _title(context)),
    const SizedBox(height: 6),
    HBarChart(
      color: expenseColor,
      items: [
        for (final o in items)
          if (o['cost_per_kg'] != null)
            BarItem(o['name'] as String, money(o['cost_per_kg']), '${formatVnd(money(o['cost_per_kg']))}/kg'),
      ],
      reference: total?['cost_per_kg'] == null ? null : money(total!['cost_per_kg']),
      referenceLabel: total?['cost_per_kg'] == null ? null : 'Cả trang trại: ${formatVnd(money(total!['cost_per_kg']))}/kg',
    ),
    const SizedBox(height: 12),
    ...items.map(card),
    if (total != null) card(total),
  ];
}

List<Widget> _materialsBody(BuildContext context, Map<String, dynamic> r) {
  final items = _list(r['items']);
  final cats = _list(r['by_category']);
  return [
    _kv('Tổng giá trị vật tư đã dùng', formatVnd(money(r['total_vnd']))),
    const Text('Tính theo giá vốn bình quân lúc xuất dùng.', style: _muted),
    if (cats.isNotEmpty) ...[
      const SizedBox(height: 12),
      Text('Theo nhóm', style: _title(context)),
      const SizedBox(height: 6),
      HBarChart(
        color: expenseColor,
        items: [
          for (final c in cats)
            BarItem(c['name'] as String, money(c['amount_vnd']), '${formatNumber(money(c['percent']))}%'),
        ],
      ),
      for (final c in cats)
        _kv(c['name'] as String, '${formatVnd(money(c['amount_vnd']))} · ${formatNumber(money(c['percent']))}%'),
    ],
    const SizedBox(height: 12),
    Text('Theo vật tư', style: _title(context)),
    if (items.isEmpty) const Text('Chưa dùng vật tư nào trong kỳ', style: _muted),
    for (final m in items)
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(m['name'] as String),
        subtitle: Text(
          '${formatQty(money(m['base_quantity']))} ${unitLabel(m['base_unit_code'] as String?)} · ${formatNumber(money(m['percent']))}%',
        ),
        trailing: Text(formatVnd(money(m['amount_vnd'])), style: const TextStyle(fontWeight: FontWeight.w600)),
        children: [
          for (final o in _list(m['by_orchard']))
            _kv(
              o['name'] as String,
              '${formatQty(money(o['base_quantity']))} ${unitLabel(m['base_unit_code'] as String?)} · ${formatVnd(money(o['amount_vnd']))}',
            ),
        ],
      ),
  ];
}

List<Widget> _laborBody(BuildContext context, Map<String, dynamic> r) {
  String sub(Map<String, dynamic> g) => '${formatNumber(money(g['workdays']))} công';
  return [
    _kv('Tổng ngày công', formatNumber(money(r['workdays']))),
    _kv('Tiền công', formatVnd(money(r['amount_vnd']))),
    _kv('Bình quân một công', _opt(r['avg_rate_vnd'], formatVnd)),
    const Text(
      'Từ các công việc đã xác nhận trong nhật ký. Công việc làm cho nhiều vườn được chia theo diện tích. '
      'Tiền thuê nhân công ghi ở Thu chi không có số ngày công nên không có ở đây, nhưng vẫn được cộng vào '
      'Nhân công ở Tổng hợp.',
      style: _muted,
    ),
    if (_list(r['by_activity_type']).isNotEmpty) ...[
      const SizedBox(height: 12),
      Text('Ngày công theo loại công việc', style: _title(context)),
      const SizedBox(height: 6),
      HBarChart(
        color: costPartColors[1],
        items: [
          for (final g in _list(r['by_activity_type']))
            BarItem(g['name'] as String, money(g['workdays']), '${formatNumber(money(g['workdays']))} công'),
        ],
      ),
    ],
    for (final (label, key) in [
      ('Theo vườn', 'by_orchard'),
      ('Theo loại công việc', 'by_activity_type'),
      ('Theo tháng', 'monthly'),
    ])
      if (_list(r[key]).isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(label, style: _title(context)),
        for (final g in _list(r[key])) _group(g, sub),
      ],
  ];
}

List<Widget> _salesBody(BuildContext context, Map<String, dynamic> r) {
  String sub(Map<String, dynamic> g) {
    final kg = money(g['weight_kg']);
    return [
      '${g['sale_count']} phiếu',
      if (kg > 0) '${formatQty(kg)} kg',
      if (g['avg_price_per_kg'] != null) 'TB ${formatVnd(money(g['avg_price_per_kg']))}/kg',
    ].join(' · ');
  }

  return [
    _kv('Số phiếu bán', '${r['sale_count'] ?? 0}'),
    _kv('Tiền bán', formatVnd(money(r['amount_vnd']))),
    _kv('Khối lượng cân', '${formatQty(money(r['weight_kg']))} kg'),
    if ((r['lump_sum_count'] ?? 0) as num > 0)
      _kv('Trong đó bán bao vườn', '${r['lump_sum_count']} phiếu · ${formatVnd(money(r['lump_sum_vnd']))}'),
    const Text('Giá bình quân/kg chỉ tính phiếu bán theo cân, không gồm bán bao vườn.', style: _muted),
    if (_list(r['by_grade']).any((g) => g['avg_price_per_kg'] != null)) ...[
      const SizedBox(height: 12),
      Text('Giá bình quân theo loại', style: _title(context)),
      const SizedBox(height: 6),
      HBarChart(
        items: [
          for (final g in _list(r['by_grade']))
            if (g['avg_price_per_kg'] != null)
              BarItem(g['name'] as String, money(g['avg_price_per_kg']), '${formatVnd(money(g['avg_price_per_kg']))}/kg'),
        ],
      ),
    ],
    if (_list(r['monthly']).isNotEmpty) ...[
      const SizedBox(height: 12),
      Text('Tiền bán theo tháng', style: _title(context)),
      const SizedBox(height: 6),
      HBarChart(
        items: [
          for (final g in _list(r['monthly']))
            BarItem(g['name'] as String, money(g['amount_vnd']), compactVnd(money(g['amount_vnd']))),
        ],
      ),
    ],
    for (final (label, key) in [('Theo người mua', 'by_buyer'), ('Theo loại', 'by_grade'), ('Theo tháng', 'monthly')])
      if (_list(r[key]).isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(label, style: _title(context)),
        for (final g in _list(r[key])) _group(g, sub),
      ],
  ];
}
