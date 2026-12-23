import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';
import 'report_screen.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/page_width.dart';

String _dateRange(Map<String, dynamic> s) {
  final end = s['end_date'] as String?;
  return '${formatDate(s['start_date'] as String)} – ${end == null ? 'nay' : formatDate(end)}';
}

/// "2.291 đ/kg" hoặc null khi chưa có sản lượng (ADR-017 quy tắc 11).
String? costPerKgLabel(Object? v) => v == null ? null : '${formatVnd(money(v))}/kg';

/// Danh sách mùa vụ để so sánh giữa các vụ (Phase 1b).
class SeasonListScreen extends ConsumerWidget {
  const SeasonListScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(seasonsProvider(orchardId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Báo cáo mùa vụ'),
        actions: [
          IconButton(
            tooltip: 'So sánh mùa vụ',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => context.push(
              Uri(path: '/reports', queryParameters: {'tab': 'seasons', 'orchard': ?orchardId}).toString(),
            ),
          ),
        ],
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'báo cáo mùa vụ', error: e, onRetry: () => ref.refresh(seasonsProvider(orchardId).future)),
        data: (c) {
          if (c == null) {
            return LoadError(what: 'báo cáo mùa vụ', error: null, onRetry: () => ref.refresh(seasonsProvider(orchardId).future));
          }
          final items = (c.value['items'] as List? ?? []).cast<Map<String, dynamic>>();
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.assessment_outlined,
              title: 'Chưa có mùa vụ nào',
              message: 'Mở một vườn và bấm "Tạo mùa vụ" để theo dõi chi phí, sản lượng theo từng vụ.',
            );
          }
          return ListView(
            padding: pagePadding(context, top: 8, bottom: 32),
            children: [
              StaleNote(fetchedAt: c.fetchedAt, stale: c.stale),
              const SizedBox(height: 8),
              for (final s in items)
                AppTile(
                  title: Text('${s['crop_cycle_name']} · ${s['orchard_name']}'),
                  subtitle: Text(
                    [
                      _dateRange(s),
                      'Chi ${compactVnd(money(s['expense_vnd']))} · thu ${compactVnd(money(s['revenue_vnd']))}',
                      if (money(s['yield_kg']) > 0)
                        '${formatNumber(money(s['yield_kg']))} kg · giá thành ${costPerKgLabel(s['cost_per_kg'])}'
                      else
                        'Chưa có sản lượng',
                    ].join('\n'),
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/seasons/${s['crop_cycle_id']}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Báo cáo một mùa vụ: chi phí (gồm phân bổ), doanh thu, sản lượng, giá thành/kg, so với vụ trước.
class SeasonReportScreen extends ConsumerWidget {
  const SeasonReportScreen({super.key, required this.cycleId});
  final String cycleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(seasonReportProvider(cycleId));
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo mùa vụ')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'báo cáo mùa vụ', error: e, onRetry: () => ref.refresh(seasonReportProvider(cycleId).future)),
        data: (c) => c == null
            ? LoadError(what: 'báo cáo mùa vụ', error: null, onRetry: () => ref.refresh(seasonReportProvider(cycleId).future))
            : _body(context, c),
      ),
    );
  }

  Widget _body(BuildContext context, Cached<Map<String, dynamic>> c) {
    final s = c.value;
    final r = (s['report'] as Map).cast<String, dynamic>();
    final sum = FinanceSummary.fromJson(r);
    final kg = money(s['yield_kg']);
    final prev = (s['previous'] as Map?)?.cast<String, dynamic>();
    final cats = (r['by_category'] as List? ?? []).cast<Map<String, dynamic>>();
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final costKg = costPerKgLabel(s['cost_per_kg']);
    return ListView(
      padding: pagePadding(context, top: 8, bottom: 32),
      children: [
        Text('${s['crop_cycle_name']} · ${s['orchard_name']}', style: Theme.of(context).textTheme.titleLarge),
        Text(_dateRange(s), style: const TextStyle(color: AppColors.textSecondary)),
        StaleNote(fetchedAt: c.fetchedAt, stale: c.stale),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(costKg == null ? 'Chi phí đến nay' : 'Giá thành', style: const TextStyle(color: AppColors.textSecondary)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    costKg ?? formatVnd(sum.expense),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                ),
                if (costKg == null)
                  const Text('Giá thành/kg hiện khi mùa vụ có sản lượng thu hoạch đã xác nhận.')
                else
                  Text('${formatVnd(sum.expense)} chi phí / ${formatNumber(kg)} kg'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _row('Sản lượng', kg > 0 ? '${formatNumber(kg)} kg' : 'Chưa có'),
        _row('Doanh thu', formatVnd(sum.revenue)),
        if (s['revenue_per_kg'] != null) _row('Giá bán bình quân', '${formatVnd(money(s['revenue_per_kg']))}/kg'),
        _row('Vật tư đã dùng', formatVnd(sum.material)),
        _row('Nhân công', formatVnd(sum.labor)),
        _row('Chi phí khác', formatVnd(sum.other)),
        if (r['allocated_vnd'] != null && money(r['allocated_vnd']) > 0)
          _row(
            '  trong đó chi phí chung phân bổ',
            formatVnd(money(r['allocated_vnd'])),
            note: ((r['allocation_basis'] as List?) ?? const []).join(', '),
          ),
        const Divider(),
        _row('Lợi nhuận', formatVnd(sum.profit), bold: true),
        // Vụ trước không có số liệu (chưa ghi gì): một dòng ghi chú thay cho bảng "0đ –" vô nghĩa.
        if (prev != null && _isEmptySeason(prev)) ...[
          const SizedBox(height: 16),
          Text(
            '${prev['crop_cycle_name']} chưa có chi phí, doanh thu hay sản lượng nên chưa so sánh được.',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ] else if (prev != null) ...[
          const SizedBox(height: 16),
          Text('So với ${prev['crop_cycle_name']} (${_dateRange(prev)})', style: title),
          const SizedBox(height: 4),
          if (s['status'] == 'OPEN') ..._openSeason(sum.expense, prev) else ...[
          _compare('Chi phí', sum.expense, money(prev['expense_vnd']), lowerIsBetter: true),
          _compare('Doanh thu', sum.revenue, money(prev['revenue_vnd'])),
          _compare('Sản lượng (kg)', kg, money(prev['yield_kg']), unit: ''),
          if (prev['cost_per_kg'] != null && s['cost_per_kg'] != null)
            _compare('Giá thành/kg', money(s['cost_per_kg']), money(prev['cost_per_kg']), lowerIsBetter: true),
          ],
        ],
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Cơ cấu chi phí', style: title),
          for (final ca in cats)
            _row(ca['name'] as String, '${formatVnd(money(ca['amount_vnd']))} · ${formatNumber(money(ca['percent']))}%'),
        ],
      ],
    );
  }

  /// Vụ chưa chốt: chỉ so chi phí tới cùng số ngày kể từ đầu vụ, màu trung tính. Doanh thu và sản lượng
  /// chưa có không phải là "giảm 100%", nên chỉ nêu số của cả vụ trước để tham khảo.
  List<Widget> _openSeason(double expense, Map<String, dynamic> prev) {
    final to = prev['same_time_to'] as String?;
    final before = money(prev['same_time_expense_vnd']);
    final pct = before == 0 ? null : ((expense - before) / before * 1000).round() / 10;
    return [
      if (to != null) ...[
        _row('Chi phí vụ này đến nay', formatVnd(expense)),
        _row('Vụ trước, cùng thời điểm', formatVnd(before), note: 'Tính đến ${formatDate(to)}'),
        if (pct != null) _row('Chênh lệch', '${pct > 0 ? '+' : ''}${formatNumber(pct)}%'),
      ],
      _row('Chi phí cả vụ trước', formatVnd(money(prev['expense_vnd']))),
      _row('Doanh thu cả vụ trước', formatVnd(money(prev['revenue_vnd']))),
      _row('Sản lượng cả vụ trước', '${formatNumber(money(prev['yield_kg']))} kg'),
      const Text(
        'Vụ này chưa chốt nên chưa so doanh thu và sản lượng.',
        style: TextStyle(color: AppColors.textSecondary),
      ),
    ];
  }

  Widget _row(String label, String value, {bool bold = false, String? note}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    // Wrap: số dài ("1,2 tỷ (vụ trước 900 tr) +12%") hoặc chữ lớn thì xuống dòng dưới thay vì tràn mép.
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              if (note != null && note.isNotEmpty)
                Text(note, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ],
        ),
        Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
      ],
      ),
    ),
  );

  Widget _compare(String label, double now, double before, {bool lowerIsBetter = false, String? unit}) {
    String fmt(double v) => unit == null ? compactVnd(v) : formatNumber(v);
    String change;
    Color color = AppColors.textSecondary;
    if (before == 0) {
      change = '–';
    } else {
      final pct = (now - before) / before * 100;
      change = '${pct >= 0 ? '+' : ''}${formatNumber((pct * 10).round() / 10)}%';
      final better = lowerIsBetter ? pct < 0 : pct > 0;
      if (pct != 0) color = better ? AppColors.primary : AppColors.error;
    }
    return _row(label, '${fmt(now)} (vụ trước ${fmt(before)}) $change', note: null)._withColor(color);
  }
}

extension on Widget {
  // Giữ đơn giản: màu thay đổi được thể hiện bằng DefaultTextStyle bao ngoài.
  Widget _withColor(Color color) => DefaultTextStyle.merge(style: TextStyle(color: color), child: this);
}

bool _isEmptySeason(Map<String, dynamic> s) =>
    money(s['expense_vnd']) == 0 && money(s['revenue_vnd']) == 0 && money(s['yield_kg']) == 0;
