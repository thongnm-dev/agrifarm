import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../domain/finance.dart';
import 'charts.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';
import 'report_screen.dart' show compactVnd;

List<Map<String, dynamic>> _list(Object? v) => (v as List? ?? const []).cast<Map<String, dynamic>>();

const _muted = TextStyle(color: AppColors.textSecondary, fontSize: 12);

String _monthLabel(String m) => '${m.substring(5)}/${m.substring(0, 4)}';

/// Xu hướng (Phase 5): thu chi 12 tháng, so với 12 tháng trước, sản lượng và giá bán theo tháng,
/// và các điểm bất thường theo luật cố định.
class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  late String? _orchardId = widget.orchardId;

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final data = ref.watch(trendsProvider(_orchardId));
    return Scaffold(
      appBar: AppBar(title: const Text('Xu hướng và bất thường')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(trendsProvider(_orchardId)),
        child: ListView(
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
            ...data.when(
              loading: () => [const Center(child: CircularProgressIndicator())],
              error: (e, _) => [Text('$e')],
              data: (c) => c == null
                  ? [const Text('Chưa có số liệu. Hãy kết nối mạng để tải xu hướng.')]
                  : [StaleNote(fetchedAt: c.fetchedAt, stale: c.stale), ..._body(context, c.value)],
            ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _body(BuildContext context, Map<String, dynamic> r) {
  final pts = _list(r['points']);
  final last12 = pts.length > 12 ? pts.sublist(pts.length - 12) : pts;
  final yoy = r['yoy'] as Map<String, dynamic>? ?? const {};
  final anomalies = _list(r['anomalies']);
  final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
  double at(Object? arr, int i) => arr is List && arr.length > i ? money(arr[i]) : 0;
  return [
    const SizedBox(height: 12),
    Text('Cần xem lại', style: title),
    const SizedBox(height: 4),
    if (anomalies.isEmpty)
      const Text('Không thấy điểm bất thường trong 12 tháng gần nhất.', style: _muted)
    else
      for (final a in anomalies) _AnomalyTile(anomaly: a),
    const SizedBox(height: 20),
    Text('12 tháng gần nhất so với 12 tháng trước', style: title),
    const SizedBox(height: 8),
    if (yoy['complete'] != true)
      const Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: Text('Chưa đủ 24 tháng số liệu nên chưa so được với năm trước.', style: _muted),
      ),
    Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        _YoyTile('Chi phí', compactVnd(at(yoy['expense_vnd'], 0)), yoy['expense_pct'], lowerIsBetter: true),
        _YoyTile('Doanh thu', compactVnd(at(yoy['revenue_vnd'], 0)), yoy['revenue_pct']),
        _YoyTile('Sản lượng', '${formatQty(at(yoy['yield_kg'], 0))} kg', yoy['yield_pct']),
      ],
    ),
    const SizedBox(height: 20),
    Text('Thu chi theo tháng', style: title),
    const SizedBox(height: 8),
    MonthBars(points: last12.map(MonthPoint.fromJson).toList()),
    const SizedBox(height: 20),
    Text('Cơ cấu chi phí theo tháng', style: title),
    const SizedBox(height: 8),
    StackedShareBars(
      partLabels: const ['Vật tư', 'Nhân công', 'Khác'],
      rows: [
        for (final p in last12)
          if (money(p['expense_vnd']) > 0)
            (
              _monthLabel(p['month'] as String),
              [money(p['material_vnd']), money(p['labor_vnd']), money(p['other_expense_vnd'])],
            ),
      ],
    ),
    if (last12.every((p) => money(p['expense_vnd']) <= 0)) const Text('Chưa có chi phí trong 12 tháng gần nhất.', style: _muted),
    const SizedBox(height: 20),
    Text('Sản lượng thu hoạch', style: title),
    const SizedBox(height: 8),
    if (pts.every((p) => money(p['yield_kg']) <= 0))
      const Text('Chưa có thu hoạch trong kỳ.', style: _muted)
    else
      HBarChart(
        items: [
          for (final p in pts)
            if (money(p['yield_kg']) > 0)
              BarItem(_monthLabel(p['month'] as String), money(p['yield_kg']), '${formatQty(money(p['yield_kg']))} kg'),
        ],
      ),
    const SizedBox(height: 20),
    Text('Giá bán bình quân/kg', style: title),
    const SizedBox(height: 8),
    if (pts.every((p) => p['avg_price_per_kg'] == null))
      const Text('Chưa có phiếu bán theo cân trong kỳ.', style: _muted)
    else
      HBarChart(
        items: [
          for (final p in pts)
            if (p['avg_price_per_kg'] != null)
              BarItem(
                _monthLabel(p['month'] as String),
                money(p['avg_price_per_kg']),
                '${formatVnd(money(p['avg_price_per_kg']))}/kg',
              ),
        ],
      ),
    const SizedBox(height: 16),
    for (final n in (r['rules'] as List? ?? const [])) Text('• $n', style: _muted),
  ];
}

class _AnomalyTile extends StatelessWidget {
  const _AnomalyTile({required this.anomaly});
  final Map<String, dynamic> anomaly;

  @override
  Widget build(BuildContext context) {
    final high = anomaly['severity'] == 'HIGH';
    final price = anomaly['kind'] == 'PRICE_DROP';
    return Card(
      margin: const EdgeInsets.only(top: 6),
      child: ListTile(
        leading: Icon(
          price ? Icons.trending_down : Icons.trending_up,
          color: high ? AppColors.error : AppColors.warning,
        ),
        title: Text('${anomaly['name']} · ${_monthLabel(anomaly['month'] as String)}'),
        subtitle: Text(anomaly['message'] as String? ?? ''),
      ),
    );
  }
}

class _YoyTile extends StatelessWidget {
  const _YoyTile(this.label, this.value, this.pct, {this.lowerIsBetter = false});
  final String label;
  final String value;
  final Object? pct;
  final bool lowerIsBetter;

  @override
  Widget build(BuildContext context) {
    final p = pct == null ? null : money(pct);
    final good = p == null || p == 0 ? null : (p > 0) != lowerIsBetter;
    return SizedBox(
      width: 108,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _muted),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text(
            p == null ? '—' : '${p > 0 ? '+' : ''}${formatNumber(p)}%',
            style: TextStyle(
              fontSize: 12,
              color: good == null ? AppColors.textSecondary : (good ? AppColors.secondary : AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}
