import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import 'finance_widgets.dart' show expenseColor, revenueColor;

/// Một dòng của biểu đồ thanh ngang.
class BarItem {
  const BarItem(this.label, this.value, this.display, {this.color});
  final String label;
  final double value;
  final String display;
  final Color? color;
}

/// Biểu đồ thanh ngang: nhãn, thanh tỷ lệ theo giá trị lớn nhất, số bên phải.
/// Giá trị âm (lỗ) vẽ màu đỏ, cùng thang độ dài theo trị tuyệt đối.
class HBarChart extends StatelessWidget {
  const HBarChart({super.key, required this.items, this.color = AppColors.secondary, this.reference, this.referenceLabel});
  final List<BarItem> items;
  final Color color;

  /// Vạch tham chiếu (vd. bình quân các vụ đã kết thúc).
  final double? reference;
  final String? referenceLabel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final maxV = [
      ...items.map((e) => e.value.abs()),
      reference?.abs() ?? 0,
    ].fold<double>(0, (m, v) => v > m ? v : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final it in items)
          // Đọc liền "tên, số" của mỗi dòng thay vì hai mẩu rời.
          MergeSemantics(child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(it.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppText.chart)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final w = maxV <= 0 ? 0.0 : (it.value.abs() / maxV * c.maxWidth).clamp(it.value != 0 ? 2.0 : 0.0, c.maxWidth);
                      final refX = reference == null || maxV <= 0 ? null : reference!.abs() / maxV * c.maxWidth;
                      return SizedBox(
                        height: 16,
                        child: Stack(
                          children: [
                            Container(
                              width: w,
                              decoration: BoxDecoration(
                                color: it.value < 0 ? AppColors.error : (it.color ?? color),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            if (refX != null)
                              Positioned(
                                left: (refX - 1).clamp(0, c.maxWidth - 2),
                                top: 0,
                                bottom: 0,
                                child: Container(width: 2, color: AppColors.textPrimary),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 84,
                  child: Text(
                    it.display,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: AppText.chart, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          )),
        if (reference != null && referenceLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Container(width: 2, height: 12, color: AppColors.textPrimary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(referenceLabel!, style: const TextStyle(fontSize: AppText.chart, color: AppColors.textSecondary)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Một nhóm cột đôi chi phí/doanh thu (vd. một mùa vụ).
class PairPoint {
  const PairPoint(this.label, this.expense, this.revenue);
  final String label;
  final double expense;
  final double revenue;
}

/// Cột đôi theo nhóm: chi phí (cam) và doanh thu (xanh). Chạm cột để xem số.
class PairedBars extends StatefulWidget {
  const PairedBars({super.key, required this.points, required this.format});
  final List<PairPoint> points;
  final String Function(double) format;

  @override
  State<PairedBars> createState() => _PairedBarsState();
}

class _PairedBarsState extends State<PairedBars> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    if (pts.isEmpty) return const SizedBox.shrink();
    final maxV = pts.fold<double>(0, (m, p) => [m, p.expense, p.revenue].reduce((a, b) => a > b ? a : b));
    if (maxV <= 0) {
      return const Text('Chưa có thu chi trong thời gian này.', style: TextStyle(color: AppColors.textSecondary));
    }
    final axisMax = niceCeil(maxV);
    const h = 120.0;
    double bar(double v) => (v / axisMax * h).clamp(v > 0 ? 2 : 0, h);
    final sel = _selected == null || _selected! >= pts.length ? null : pts[_selected!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BarAxisFrame(
          axisMax: axisMax,
          barHeight: h,
          labelHeight: 38,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < pts.length; i++)
                Expanded(
                  child: BarGroupSemantics(
                    label: '${pts[i].label.replaceAll('\n', ' ')}: chi ${widget.format(pts[i].expense)}, '
                        'thu ${widget.format(pts[i].revenue)}',
                    selected: _selected == i,
                    onTap: () => setState(() => _selected = _selected == i ? null : i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(width: 10, height: bar(pts[i].expense), color: expenseColor),
                            const SizedBox(width: 2),
                            Container(width: 10, height: bar(pts[i].revenue), color: revenueColor),
                          ],
                        ),
                        SizedBox(
                          height: 38,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              pts[i].label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: AppText.chart,
                                height: 1.2,
                                fontWeight: _selected == i ? FontWeight.w800 : FontWeight.w400,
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
        ),
        const SizedBox(height: 4),
        if (sel != null)
          Text(
            '${sel.label.replaceAll('\n', ' · ')}: chi ${widget.format(sel.expense)} · thu ${widget.format(sel.revenue)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          )
        else
          const Row(
            children: [
              LegendDot(color: expenseColor, label: 'Chi phí'),
              SizedBox(width: 16),
              LegendDot(color: revenueColor, label: 'Doanh thu'),
            ],
          ),
      ],
    );
  }
}

class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, required this.label});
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

/// Màu cơ cấu chi phí: vật tư, nhân công, khác.
const costPartColors = [Color(0xFFE8833A), Color(0xFF3F7FBF), Color(0xFF9E9E8E)];

/// Thanh 100% thể hiện cơ cấu (vd. vật tư/nhân công/khác) của mỗi dòng.
class StackedShareBars extends StatelessWidget {
  const StackedShareBars({super.key, required this.rows, required this.partLabels, this.colors = costPartColors});
  final List<(String, List<double>)> rows;
  final List<String> partLabels;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, parts) in rows)
          Semantics(container: true, label: _describe(label, parts), excludeSemantics: true, child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppText.chart)),
                ),
                const SizedBox(width: 6),
                Expanded(child: _share(parts)),
              ],
            ),
          )),
        const SizedBox(height: 4),
        Wrap(
          spacing: 16,
          children: [for (var i = 0; i < partLabels.length; i++) LegendDot(color: colors[i % colors.length], label: partLabels[i])],
        ),
      ],
    );
  }

  /// "Vụ 2026: vật tư 60%, nhân công 30%, khác 10%".
  String _describe(String label, List<double> parts) {
    final total = parts.fold<double>(0, (a, b) => a + (b > 0 ? b : 0));
    final shares = [
      for (var i = 0; i < parts.length; i++)
        if (parts[i] > 0) '${partLabels[i]} ${(parts[i] / total * 100).toStringAsFixed(0)}%',
    ];
    return '$label: ${shares.isEmpty ? 'chưa có số liệu' : shares.join(', ')}';
  }

  Widget _share(List<double> parts) {
    final total = parts.fold<double>(0, (a, b) => a + (b > 0 ? b : 0));
    if (total <= 0) {
      return Container(height: 16, color: AppColors.outline);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 16,
        child: Row(
          children: [
            for (var i = 0; i < parts.length; i++)
              if (parts[i] > 0)
                Expanded(
                  flex: (parts[i] / total * 1000).round().clamp(1, 1000),
                  child: Tooltip(
                    message: '${partLabels[i]}: ${(parts[i] / total * 100).toStringAsFixed(0)}%',
                    child: Container(color: colors[i % colors.length]),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Làm tròn lên mốc "đẹp" (1; 1,5; 2; 2,5; 3; 4; 5; 6; 8 × 10ⁿ) để trục giá trị có số dễ đọc.
double niceCeil(double v) {
  if (v <= 0) return 1;
  final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  for (final m in const [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]) {
    if (v <= m * exp) return m * exp;
  }
  return 10 * exp;
}

/// Nhãn ngắn cho trục giá trị: 0, 500k, 12 tr, 1,5 tỷ.
String axisLabel(double v) {
  String n(double x) => formatNumber((x * 10).round() / 10);
  if (v == 0) return '0';
  if (v.abs() >= 1e9) return '${n(v / 1e9)} tỷ';
  if (v.abs() >= 1e6) return '${n(v / 1e6)} tr';
  if (v.abs() >= 1e3) return '${n(v / 1e3)}k';
  return n(v);
}

/// Một nhóm cột chạm được: trình đọc màn hình đọc [label] (tên nhóm và số tiền) thay cho hình vẽ.
class BarGroupSemantics extends StatelessWidget {
  const BarGroupSemantics({super.key, required this.label, required this.selected, required this.onTap, required this.child});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
  );
}

/// Khung biểu đồ cột có trục giá trị bên trái và vạch lưới ngang (0, giữa, đỉnh),
/// để đọc được độ lớn mà không phải chạm từng cột.
/// [child] cao đúng [barHeight] + [labelHeight]: phần cột ở trên, nhãn nhóm ở dưới.
class BarAxisFrame extends StatelessWidget {
  const BarAxisFrame({
    super.key,
    required this.axisMax,
    required this.barHeight,
    required this.labelHeight,
    required this.child,
  });

  final double axisMax;
  final double barHeight;
  final double labelHeight;
  final Widget child;

  static const _axisWidth = 44.0;
  static const _style = TextStyle(fontSize: AppText.chart, color: AppColors.textSecondary, height: 1);

  @override
  Widget build(BuildContext context) {
    // Nhãn trục cố định cỡ chữ để không chồng lên nhau khi người dùng tăng cỡ chữ hệ thống.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: barHeight + labelHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Số trên trục chỉ để ước lượng bằng mắt; trình đọc màn hình đọc số thật của từng cột.
            ExcludeSemantics(child: SizedBox(
              width: _axisWidth,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i <= 2; i++)
                    Positioned(
                      right: 6,
                      top: barHeight * (1 - i / 2) - 7,
                      child: Text(axisLabel(axisMax * i / 2), style: _style, maxLines: 1),
                    ),
                ],
              ),
            )),
            Expanded(
              child: CustomPaint(
                painter: _GridPainter(barHeight),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.barHeight);
  final double barHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.outline
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = barHeight * (1 - i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.barHeight != barHeight;
}
