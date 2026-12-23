import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Các khối giao diện dùng chung theo mockup đã chốt (2026-12-21):
/// thẻ trắng bóng mềm, ô biểu tượng nền xanh nhạt, tiêu đề mục có liên kết "Xem chi tiết",
/// chip trạng thái, đường xu hướng nhỏ, biểu đồ đường, ảnh bìa vườn.

/// Thẻ trắng bo 16, đổ bóng mềm; bấm được khi có [onTap].
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.symmetric(vertical: 6),
    this.color = AppColors.surface,
    this.radius = 16,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: r, boxShadow: AppColors.cardShadow),
        child: Material(
          color: color,
          borderRadius: r,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Biểu tượng trong ô vuông bo góc nền nhạt (ô số liệu, dòng cài đặt, dòng nhật ký).
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.color = AppColors.primary,
    this.background = AppColors.greenSoft,
    this.size = 36,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.3)),
    child: Icon(icon, color: color, size: size * 0.58),
  );
}

/// Ô số liệu nhỏ của lưới 2 cột (Tổng thu, Lợi nhuận, Diện tích, Sản lượng).
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.iconColor = AppColors.primary,
    this.iconBackground = AppColors.greenSoft,
    this.valueColor = AppColors.textPrimary,
    this.color = AppColors.surface,
    this.footer,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color iconBackground;
  final Color valueColor;
  final Color color;

  /// Dòng nhỏ dưới số (ví dụ "↑ 12%").
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      color: color,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, color: iconColor, background: iconBackground, size: 32),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.muted,
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
          ]),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700, color: valueColor),
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}

/// Lưới 2 cột cho các [StatTile], hai ô cùng hàng cao bằng nhau.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children, this.spacing = 12});
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => Column(children: [
    for (var i = 0; i < children.length; i += 2)
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: children[i]),
            SizedBox(width: spacing),
            Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
          ]),
        ),
      ),
  ]);
}

/// Tiêu đề mục: chữ đậm bên trái, liên kết xanh "Xem chi tiết >" bên phải.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.icon, this.trailing});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, color: AppColors.primary, size: 22), const SizedBox(width: 8)],
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
        ),
        ?trailing,
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              foregroundColor: AppColors.primary,
              textStyle: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.label, fontWeight: FontWeight.w600),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(action!),
              const Icon(Icons.chevron_right, size: 18),
            ]),
          ),
      ]),
    );
  }
}

/// Chip trạng thái dạng viên: nền nhạt, chữ đậm cùng màu (Đang hoạt động, Bảo trì, Online).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.color = AppColors.secondary, this.dot = false, this.onDark = false});
  final String label;
  final Color color;
  final bool dot;

  /// Đặt trên ảnh hoặc nền xanh đậm: nền trắng mờ, chữ trắng.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : AppColors.readable(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.22) : color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: 7, height: 7, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
          const SizedBox(width: 5),
        ],
        Flexible(child: Text(label, style: TextStyle(fontSize: AppText.caption, fontWeight: FontWeight.w600, color: fg))),
      ]),
    );
  }
}

/// Thẻ nổi bật nền xanh chuyển màu (thẻ "Tổng chi phí tháng này").
class HeroGradientCard extends StatelessWidget {
  const HeroGradientCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Đủ đậm để chữ trắng đạt trên 5:1 ở mọi điểm, đọc được ngoài nắng.
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primary, AppColors.primaryDark],
  );

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: r,
        boxShadow: const [BoxShadow(color: Color(0x331E7A2E), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Đường xu hướng nhỏ có tô mờ bên dưới (trong thẻ nổi bật).
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, required this.semanticsLabel, this.color = Colors.white, this.height = 44});

  /// Câu tóm tắt cho trình đọc màn hình.
  final String semanticsLabel;
  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: Semantics(
      container: true,
      image: true,
      label: semanticsLabel,
      child: CustomPaint(size: Size.infinite, painter: _SparkPainter(values, color)),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxV = values.reduce(math.max);
    final minV = values.reduce(math.min);
    final span = maxV - minV == 0 ? 1.0 : maxV - minV;
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1), size.height - 4 - (values[i] - minV) / span * (size.height - 8)),
    ];
    final line = _smooth(pts);
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}

/// Đường cong mềm qua các điểm (Catmull-Rom → Bézier).
Path _smooth(List<Offset> p) {
  final path = Path()..moveTo(p.first.dx, p.first.dy);
  for (var i = 0; i < p.length - 1; i++) {
    final p0 = i == 0 ? p[i] : p[i - 1];
    final p1 = p[i];
    final p2 = p[i + 1];
    final p3 = i + 2 < p.length ? p[i + 2] : p2;
    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}

/// Một đường của [LineChart].
class LineSeries {
  const LineSeries(this.label, this.values, this.color);
  final String label;
  final List<double> values;
  final Color color;
}

/// Biểu đồ đường nhiều chuỗi có trục giá trị, vạch lưới và nhãn tháng (mockup Báo cáo tài chính).
/// Chạm vào một cột tháng để hiện số của tháng đó qua [onSelect].
class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.labels,
    required this.series,
    this.height = 170,
    this.axisLabel,
    this.describe,
    this.onSelect,
  });

  /// Cách đọc số đầy đủ cho trình đọc màn hình; mặc định dùng [axisLabel].
  final String Function(double v)? describe;

  final List<String> labels;
  final List<LineSeries> series;
  final double height;
  final String Function(double v)? axisLabel;
  final ValueChanged<int?>? onSelect;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final n = widget.labels.length;
    if (n == 0) return const SizedBox.shrink();
    final maxV = widget.series.fold<double>(
      0,
      (m, s) => s.values.fold<double>(m, (a, b) => b > a ? b : a),
    );
    if (maxV <= 0) {
      return const Text('Chưa có số liệu trong thời gian này.', style: TextStyle(color: AppColors.textSecondary));
    }
    final axisMax = _niceCeil(maxV);
    final fmt = widget.axisLabel ?? (v) => v.toStringAsFixed(0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Column(children: [
        Wrap(spacing: 16, children: [
          for (final s in widget.series)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(s.label, style: const TextStyle(fontSize: AppText.chart, color: AppColors.textSecondary)),
            ]),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(builder: (context, c) {
            const axisW = 40.0;
            final plotW = c.maxWidth - axisW;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final x = d.localPosition.dx - axisW;
                if (x < 0 || n < 2) return;
                final i = (x / plotW * (n - 1)).round().clamp(0, n - 1);
                setState(() => _sel = _sel == i ? null : i);
                widget.onSelect?.call(_sel);
              },
              child: Semantics(
                container: true,
                image: true,
                label: [
                  'Biểu đồ ${widget.series.map((s) => s.label.toLowerCase()).join(' và ')}',
                  for (var i = 0; i < n; i++)
                    '${widget.labels[i]}: ${widget.series.map((s) => '${s.label.toLowerCase()} ${(widget.describe ?? fmt)(s.values[i])}').join(', ')}',
                ].join('. '),
                child: CustomPaint(
                  size: Size(c.maxWidth, widget.height),
                  painter: _LinePainter(
                    labels: widget.labels,
                    series: widget.series,
                    axisMax: axisMax,
                    axisW: axisW,
                    fmt: fmt,
                    selected: _sel,
                  ),
                ),
              ),
            );
          }),
        ),
      ]),
    );
  }
}

double _niceCeil(double v) {
  if (v <= 0) return 1;
  final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  for (final m in const [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]) {
    if (v <= m * exp) return m * exp;
  }
  return 10 * exp;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.labels,
    required this.series,
    required this.axisMax,
    required this.axisW,
    required this.fmt,
    required this.selected,
  });

  final List<String> labels;
  final List<LineSeries> series;
  final double axisMax;
  final double axisW;
  final String Function(double) fmt;
  final int? selected;

  static const _labelH = 20.0;

  void _text(Canvas c, String s, Offset at, {TextAlign align = TextAlign.left, double width = 40}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.chart, color: AppColors.textSecondary),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: width, maxWidth: width);
    tp.paint(c, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plotH = size.height - _labelH;
    final plotW = size.width - axisW;
    final grid = Paint()
      ..color = const Color(0xFFE9ECE6)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = plotH * (1 - i / 4) + 2;
      canvas.drawLine(Offset(axisW, y), Offset(size.width, y), grid);
      _text(canvas, fmt(axisMax * i / 4), Offset(0, y - 7), align: TextAlign.right, width: axisW - 6);
    }
    final n = labels.length;
    double xAt(int i) => n == 1 ? axisW + plotW / 2 : axisW + 8 + (plotW - 16) * i / (n - 1);
    for (var i = 0; i < n; i++) {
      _text(canvas, labels[i], Offset(xAt(i) - 20, plotH + 6), align: TextAlign.center);
    }
    if (selected != null) {
      canvas.drawLine(
        Offset(xAt(selected!), 2),
        Offset(xAt(selected!), plotH + 2),
        Paint()
          ..color = AppColors.textTertiary
          ..strokeWidth = 1,
      );
    }
    for (final s in series) {
      if (s.values.isEmpty) continue;
      final pts = [
        for (var i = 0; i < s.values.length && i < n; i++) Offset(xAt(i), plotH * (1 - s.values[i] / axisMax) + 2),
      ];
      if (pts.length >= 2) {
        final line = _smooth(pts);
        final fill = Path.from(line)
          ..lineTo(pts.last.dx, plotH + 2)
          ..lineTo(pts.first.dx, plotH + 2)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [s.color.withValues(alpha: 0.18), s.color.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(0, 0, size.width, plotH)),
        );
        canvas.drawPath(
          line,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
      for (var i = 0; i < pts.length; i++) {
        final big = i == selected;
        canvas.drawCircle(pts[i], big ? 5 : 3.5, Paint()..color = s.color);
        canvas.drawCircle(pts[i], big ? 2.5 : 1.6, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.series != series || old.labels != labels || old.selected != selected || old.axisMax != axisMax;
}

/// Ảnh bìa vườn khi chưa có ảnh chụp: tranh vẽ hàng cây sầu riêng trên đồi, trời xanh.
/// [seed] đổi chút bố cục để các vườn trong danh sách không giống hệt nhau.
class OrchardCover extends StatelessWidget {
  const OrchardCover({super.key, this.seed = 0, this.child, this.borderRadius});
  final int seed;
  final Widget? child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: CustomPaint(
        painter: _CoverPainter(seed),
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.seed);
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9FD3F2), Color(0xFFDDF0F7), Color(0xFFB9DE9A)],
          stops: [0, 0.45, 0.62],
        ).createShader(rect),
    );
    final rnd = math.Random(seed);
    // Đồi xa.
    final hill = Path()..moveTo(0, h * 0.55);
    hill.quadraticBezierTo(w * (0.25 + rnd.nextDouble() * 0.1), h * 0.36, w * 0.55, h * 0.5);
    hill.quadraticBezierTo(w * 0.8, h * 0.6, w, h * 0.42);
    hill
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF8CC47A));
    // Mặt đất.
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.62, w, h * 0.38),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7DB862), Color(0xFF4E8C3A)],
        ).createShader(Rect.fromLTWH(0, h * 0.62, w, h * 0.38)),
    );
    // Hàng cây: xa nhỏ và nhạt, gần to và đậm.
    final rows = [
      (y: 0.6, r: 0.07, c: const Color(0xFF3F8A3A), n: 9),
      (y: 0.74, r: 0.1, c: const Color(0xFF2F7A2E), n: 6),
      (y: 0.92, r: 0.15, c: const Color(0xFF226B25), n: 4),
    ];
    for (final row in rows) {
      final r = row.r * h;
      final step = w / (row.n - 1);
      final offset = rnd.nextDouble() * step * 0.5;
      for (var i = -1; i <= row.n; i++) {
        final x = i * step + offset;
        final y = row.y * h;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, y + r * 0.6), width: r * 0.22, height: r * 1.0),
          Paint()..color = const Color(0xFF5B4630),
        );
        final crown = Paint()..color = row.c;
        canvas.drawCircle(Offset(x, y - r * 0.15), r, crown);
        canvas.drawCircle(Offset(x - r * 0.55, y + r * 0.15), r * 0.7, crown);
        canvas.drawCircle(Offset(x + r * 0.55, y + r * 0.15), r * 0.7, crown);
        canvas.drawCircle(
          Offset(x - r * 0.3, y - r * 0.45),
          r * 0.42,
          Paint()..color = Colors.white.withValues(alpha: 0.13),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.seed != seed;
}

/// Biểu đồ vòng tỉ lệ (mockup "Chi tiết theo danh mục"); [center] hiện giữa vòng.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.values, required this.colors, this.size = 132, this.center});
  final List<double> values;
  final List<Color> colors;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _DonutPainter(values, colors),
      child: center == null ? null : Center(child: center),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors);
  final List<double> values;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (a, b) => a + (b > 0 ? b : 0));
    final stroke = size.width * 0.17;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total <= 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, p..color = const Color(0xFFE6EAE4));
      return;
    }
    var start = -math.pi / 2;
    // Khe trắng nhỏ giữa các phần để phân biệt khi hai màu gần nhau.
    const gap = 0.025;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = 2 * math.pi * values[i] / total;
      canvas.drawArc(rect, start, sweep > gap * 2 ? sweep - gap : sweep, false, p..color = colors[i % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.values != values || old.colors != colors;
}
