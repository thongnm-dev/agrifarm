import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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

double? _num(Object? v) => v == null ? null : money(v);

const _muted = TextStyle(color: AppColors.textSecondary, fontSize: 12);

/// Số biểu đồ hiển thị tối đa, để cột không quá hẹp.
const _chartSeasons = 8;

/// Phân tích mùa vụ (Phase 5): so sánh chi phí, doanh thu, năng suất và giá thành giữa các mùa vụ.
/// Là một tab của màn Báo cáo ([ReportsScreen]); bộ lọc vườn nằm ở màn cha.
class SeasonAnalyticsBody extends ConsumerWidget {
  const SeasonAnalyticsBody({super.key, this.orchardId});
  final String? orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(seasonAnalyticsProvider(orchardId));
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(seasonAnalyticsProvider(orchardId)),
      child: ListView(
        padding: pagePadding(context, top: 8, bottom: 32),
        children: [
          ...data.when(
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (e, _) => [LoadError(what: 'so sánh mùa vụ', error: e, onRetry: () => ref.refresh(seasonAnalyticsProvider(orchardId).future), compact: true)],
            data: (c) => c == null
                ? [LoadError(what: 'so sánh mùa vụ', error: null, onRetry: () => ref.refresh(seasonAnalyticsProvider(orchardId).future), compact: true)]
                : [
                    StaleNote(fetchedAt: c.fetchedAt, stale: c.stale),
                    ..._body(context, c.value, allOrchards: orchardId == null),
                  ],
          ),
        ],
      ),
    );
  }
}

String _label(Map<String, dynamic> s, {required bool allOrchards}) =>
    allOrchards ? '${s['crop_cycle_name']} · ${s['orchard_name']}' : s['crop_cycle_name'] as String;

List<Widget> _body(BuildContext context, Map<String, dynamic> r, {required bool allOrchards}) {
  final items = _list(r['items']);
  if (items.isEmpty) {
    return [
      const EmptyState(
        icon: Icons.insights_outlined,
        title: 'Chưa có mùa vụ nào',
        message: 'Mở một vườn và bấm "Tạo mùa vụ" để bắt đầu so sánh giữa các vụ.',
      ),
    ];
  }
  final bm = r['benchmark'] as Map<String, dynamic>? ?? const {};
  // Biểu đồ đọc từ trái sang phải theo thời gian: cũ trước, mới sau.
  final chart = items.take(_chartSeasons).toList().reversed.toList();
  final bmCost = _num(bm['cost_per_kg']);
  final bmKgTree = _num(bm['kg_per_tree']);
  final closed = (bm['closed_seasons'] as num?)?.toInt() ?? 0;
  final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
  return [
    const SizedBox(height: 12),
    Text('Chi phí và doanh thu theo mùa vụ', style: title),
    const SizedBox(height: 8),
    PairedBars(
      points: [
        for (final s in chart)
          // Nhãn cột hai dòng (vụ / vườn): cột hẹp, một dòng dài bị cắt mất cả tên vụ.
          PairPoint(
            allOrchards
                ? '${_shortSeason(s['crop_cycle_name'] as String)}\n${_shortOrchard(s['orchard_name'] as String? ?? '')}'
                : _shortSeason(s['crop_cycle_name'] as String),
            money(s['expense_vnd']),
            money(s['revenue_vnd']),
          ),
      ],
      format: compactVnd,
    ),
    const SizedBox(height: 20),
    Text('Giá thành mỗi kg', style: title),
    const SizedBox(height: 8),
    if (chart.every((s) => (_num(s['cost_per_kg']) ?? 0) <= 0))
      const Text('Chưa có mùa vụ nào có sản lượng thu hoạch.', style: _muted)
    else
      HBarChart(
        color: expenseColor,
        items: [
          // Chỉ vụ có sản lượng: dòng "—" của vụ chưa thu hoạch chỉ làm dài biểu đồ.
          for (final s in chart.where((s) => (_num(s['cost_per_kg']) ?? 0) > 0))
            BarItem(
              _label(s, allOrchards: allOrchards),
              _num(s['cost_per_kg']) ?? 0,
              '${formatVnd(money(s['cost_per_kg']))}/kg',
            ),
        ],
        reference: (bmCost ?? 0) > 0 ? bmCost : null,
        referenceLabel: (bmCost ?? 0) <= 0 ? null : 'Bình quân $closed vụ đã kết thúc: ${formatVnd(bmCost!)}/kg',
      ),
    const SizedBox(height: 20),
    Text('Năng suất (kg/cây)', style: title),
    const SizedBox(height: 8),
    if (chart.every((s) => (_num(s['kg_per_tree']) ?? 0) <= 0))
      const Text('Cần sản lượng và số cây cho trái để tính năng suất.', style: _muted)
    else
      HBarChart(
        items: [
          for (final s in chart.where((s) => (_num(s['kg_per_tree']) ?? 0) > 0))
            BarItem(
              _label(s, allOrchards: allOrchards),
              _num(s['kg_per_tree']) ?? 0,
              '${formatNumber(money(s['kg_per_tree']))} kg',
            ),
        ],
        reference: (bmKgTree ?? 0) > 0 ? bmKgTree : null,
        referenceLabel: (bmKgTree ?? 0) <= 0 ? null : 'Bình quân vụ đã kết thúc: ${formatNumber(bmKgTree!)} kg/cây',
      ),
    const SizedBox(height: 20),
    Text('Cơ cấu chi phí', style: title),
    const SizedBox(height: 8),
    StackedShareBars(
      partLabels: const ['Vật tư', 'Nhân công', 'Khác'],
      rows: [
        for (final s in chart.where((s) => money(s['expense_vnd']) > 0))
          (
            _label(s, allOrchards: allOrchards),
            [money(s['material_vnd']), money(s['labor_vnd']), money(s['other_expense_vnd'])],
          ),
      ],
    ),
    const SizedBox(height: 20),
    Text('Chi tiết từng mùa vụ', style: title),
    const SizedBox(height: 4),
    for (final s in items) _SeasonCard(season: s, allOrchards: allOrchards),
    const SizedBox(height: 8),
    for (final n in (r['notes'] as List? ?? const [])) Text('• $n', style: _muted),
  ];
}

class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.season, required this.allOrchards});
  final Map<String, dynamic> season;
  final bool allOrchards;

  @override
  Widget build(BuildContext context) {
    final s = season;
    final open = s['status'] == 'OPEN';
    // Vụ đang diễn ra mới đi được một phần chặng, so với cả vụ trước thì ra "-100%" doanh thu,
    // "-70%" chi phí... dễ hiểu nhầm: chỉ so sánh khi vụ đã kết thúc.
    final ch = open ? null : s['change'] as Map<String, dynamic>?;
    String opt(Object? v, String Function(double) f) => v == null ? '—' : f(money(v));
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: () => context.push('/seasons/${s['crop_cycle_id']}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _label(s, allOrchards: allOrchards),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  if (open)
                    const Chip(label: Text('Đang diễn ra'), visualDensity: VisualDensity.compact),
                ],
              ),
              Text(
                '${formatDate(s['start_date'] as String)} – ${s['end_date'] == null ? 'nay' : formatDate(s['end_date'] as String)}'
                ' · ${s['duration_days']} ngày · ${s['bearing_trees'] ?? 0} cây cho trái',
                style: _muted,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _Metric('Chi phí', compactVnd(money(s['expense_vnd'])), ch?['expense_pct'], lowerIsBetter: true),
                  _Metric('Doanh thu', compactVnd(money(s['revenue_vnd'])), ch?['revenue_pct']),
                  _Metric('Lợi nhuận', compactVnd(money(s['profit_vnd'])), ch?['profit_pct']),
                  _Metric('Sản lượng', '${formatQty(money(s['yield_kg']))} kg', ch?['yield_pct']),
                  _Metric('Giá thành', opt(s['cost_per_kg'], (v) => '${formatVnd(v)}/kg'), ch?['cost_per_kg_pct'], lowerIsBetter: true),
                  _Metric('Năng suất', opt(s['kg_per_tree'], (v) => '${formatNumber(v)} kg/cây'), ch?['kg_per_tree_pct']),
                  _Metric('Lãi/ha', opt(s['profit_per_ha'], compactVnd), null),
                  _Metric('Lãi trên chi phí', opt(s['return_pct'], (v) => '${formatNumber(v)}%'), null),
                ],
              ),
              if (ch != null) ...[
                const SizedBox(height: 8),
                Text('So với ${ch['prev_crop_cycle_name']}', style: _muted),
                for (final d in _list(ch['drivers']))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    // Be Vietnam Pro không có ký tự ▲ ▼ →: dùng biểu tượng và gạch nối.
                    child: Builder(builder: (_) {
                      final up = money(d['delta_vnd']) > 0;
                      final color = up ? AppColors.costText : AppColors.successText;
                      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(up ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: color),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${d['name']}: ${up ? '+' : '−'}${compactVnd(money(d['delta_vnd']).abs())} '
                            '(từ ${compactVnd(money(d['previous_vnd']))} lên ${compactVnd(money(d['current_vnd']))})'
                                .replaceFirst(up ? '' : ' lên ', up ? '' : ' xuống '),
                            style: TextStyle(fontSize: 13, color: color),
                          ),
                        ),
                      ]);
                    }),
                  ),
              ],
              if (open) const Text('Mùa vụ chưa kết thúc: số liệu còn thay đổi, so sánh với vụ trước khi vụ kết thúc.', style: _muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một chỉ số kèm % thay đổi so với vụ trước. Màu theo hướng tốt/xấu, không theo dấu.
class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.pct, {this.lowerIsBetter = false});
  final String label;
  final String value;
  final Object? pct;
  final bool lowerIsBetter;

  @override
  Widget build(BuildContext context) {
    final p = pct == null ? null : money(pct);
    final good = p == null || p == 0 ? null : (p > 0) != lowerIsBetter;
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _muted),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (p != null)
            Text(
              '${p > 0 ? '+' : ''}${formatNumber(p)}%',
              style: TextStyle(
                fontSize: 12,
                color: good == null ? AppColors.textSecondary : (good ? AppColors.successText : AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Vụ 2025-2026" → "25-26" cho nhãn cột biểu đồ; tên khác giữ nguyên.
String _shortSeason(String name) {
  final n = name.replaceFirst(RegExp(r'^\s*[Vv]ụ\s+'), '');
  return n.replaceAllMapped(RegExp(r'\b20(\d\d)\b'), (m) => m[1]!);
}

/// "Vườn A - Ri6" → "Vườn A": phần trước dấu gạch là tên ngắn người dùng hay đặt.
String _shortOrchard(String name) {
  final i = name.indexOf(' - ');
  return i > 0 ? name.substring(0, i) : name;
}
