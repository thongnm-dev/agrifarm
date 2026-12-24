import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../domain/iot.dart';
import '../../../core/widgets/app_tile.dart';

/// Màu theo mức; luôn đi kèm biểu tượng + chữ, không chỉ dựa vào màu (WF-13).
Color levelColor(SensorLevel l) => switch (l) {
  SensorLevel.low => AppColors.warning,
  SensorLevel.high => AppColors.chartCost,
  SensorLevel.normal => AppColors.secondary,
  SensorLevel.unknown => AppColors.textSecondary,
};

IconData levelIcon(SensorLevel l) => switch (l) {
  SensorLevel.low => Icons.arrow_downward,
  SensorLevel.high => Icons.arrow_upward,
  SensorLevel.normal => Icons.check_circle_outline,
  SensorLevel.unknown => Icons.remove_circle_outline,
};

class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level, this.stale = false, this.label});
  final SensorLevel level;
  final bool stale;

  /// Thay chữ mặc định của mức, ví dụ "1/2 điểm thấp" cho số tổng hợp của vườn.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = stale
        ? (Icons.history, 'Số đo cũ', AppColors.textSecondary)
        : (levelIcon(level), label ?? level.label, AppColors.readable(levelColor(level)));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(color: color, fontSize: AppText.caption, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class OnlineDot extends StatelessWidget {
  const OnlineDot({super.key, required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? AppColors.successText : AppColors.error;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(online ? Icons.circle : Icons.cloud_off, size: 10, color: color),
      const SizedBox(width: 4),
      Text(online ? 'Trực tuyến' : 'Mất kết nối', style: TextStyle(color: color, fontSize: AppText.caption, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// "Độ ẩm đất 54%, thấp" cho trình đọc màn hình: màu và cung vẽ không đọc được.
String _moistureLabel(double? value, SensorLevel level, bool stale, [String? range]) => [
  value == null ? 'Độ ẩm đất: chưa có số đo' : 'Độ ẩm đất ${formatSensorNumber(value)}%',
  if (value != null) stale ? 'số đo cũ' : level.label.toLowerCase(),
  if (range != null) 'ngưỡng $range',
].join(', ');

/// Vòng độ ẩm đất (đầu trang WF-13 theo layout M2-5).
class MoistureRing extends StatelessWidget {
  const MoistureRing({super.key, required this.value, required this.level, this.stale = false, this.size = 132});
  final double? value;
  final SensorLevel level;
  final bool stale;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = stale ? AppColors.textSecondary : levelColor(level == SensorLevel.unknown ? SensorLevel.normal : level);
    return Semantics(container: true, label: _moistureLabel(value, level, stale), excludeSemantics: true, child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(fraction: ((value ?? 0) / 100).clamp(0, 1).toDouble(), color: color),
        // Chữ co lại cho vừa lòng vòng (vòng nhỏ 88 ở tab Tưới của vườn, chữ lớn 130%).
        child: Padding(
          padding: EdgeInsets.all(size * 0.16),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              value == null ? '—' : '${formatSensorNumber(value!)}%',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: AppText.display,
                fontWeight: FontWeight.w800,
                color: stale ? AppColors.textSecondary : AppColors.textPrimary,
              ),
            ),
            // Vòng nhỏ không đủ chỗ cho nhãn (chữ co còn ~6 điểm): nơi dùng tự ghi "Độ ẩm đất" bên cạnh.
            if (size >= 120)
              const Text('Độ ẩm đất', maxLines: 1, softWrap: false, style: AppText.muted),
              ]),
            ),
          ),
        ),
      ),
    ));
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.fraction, required this.color});
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppColors.outline;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(r, 0, 2 * math.pi, false, bg);
    if (fraction > 0) canvas.drawArc(r, -math.pi / 2, 2 * math.pi * fraction, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction || old.color != color;
}

/// Đồng hồ nửa vòng độ ẩm đất (mockup "Cảm biến & Tưới tự động"): cung xanh chuyển màu,
/// số % lớn ở giữa, ngưỡng mong muốn ở dưới.
class MoistureGauge extends StatelessWidget {
  const MoistureGauge({super.key, required this.value, required this.level, this.stale = false, this.range, this.width = 240});
  final double? value;
  final SensorLevel level;
  final bool stale;

  /// Ví dụ "60–80%": ngưỡng thấp–cao của cảm biến.
  final String? range;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = stale ? AppColors.textSecondary : levelColor(level == SensorLevel.unknown ? SensorLevel.normal : level);
    return Semantics(container: true, label: _moistureLabel(value, level, stale, range), excludeSemantics: true, child: SizedBox(
      width: width,
      height: width * 0.62,
      child: CustomPaint(
        painter: _GaugePainter(fraction: ((value ?? 0) / 100).clamp(0, 1).toDouble(), color: color, stale: stale),
        child: Align(
          alignment: const Alignment(0, 0.75),
          // Chữ phóng to thì co lại trong lòng cung thay vì tràn ra ngoài.
          child: FractionallySizedBox(widthFactor: 0.72, heightFactor: 0.55, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomCenter, child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              value == null ? '—' : '${formatSensorNumber(value!)}%',
              style: TextStyle(
                fontSize: AppText.display,
                fontWeight: FontWeight.w700,
                height: 1.1,
                color: stale ? AppColors.textSecondary : AppColors.textPrimary,
              ),
            ),
            Text(range == null ? 'Độ ẩm đất' : 'Độ ẩm đất ($range)',
                style: AppText.muted),
          ]))),
        ),
      ),
    ));
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.fraction, required this.color, required this.stale});
  final double fraction;
  final Color color;
  final bool stale;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final r = size.width / 2 - stroke / 2;
    final center = Offset(size.width / 2, r + stroke / 2);
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = AppColors.track,
    );
    if (fraction <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    if (stale) {
      fg.color = color;
    } else {
      fg.shader = SweepGradient(
        startAngle: math.pi,
        endAngle: 2 * math.pi,
        colors: [color.withValues(alpha: 0.45), color],
      ).createShader(rect);
    }
    canvas.drawArc(rect, math.pi, math.pi * fraction, false, fg);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.fraction != fraction || old.color != color || old.stale != stale;
}

class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.icon, required this.label, required this.value, this.dim = false});
  final IconData icon;
  final String label;
  final String value;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            value,
            style: TextStyle(
              fontSize: AppText.titleSmall,
              fontWeight: FontWeight.w700,
              color: dim ? AppColors.textSecondary : AppColors.textPrimary,
            ),
          ),
          Text(label, style: AppText.muted),
        ]),
      ]),
    );
  }
}

/// Biểu đồ đường số đo theo thời gian: đường trung bình + dải min–max mỗi khoảng.
class SensorLineChart extends StatelessWidget {
  const SensorLineChart({
    super.key,
    required this.points,
    required this.period,
    this.thresholdLow,
    this.thresholdHigh,
    this.height = 160,
  });

  final List<ReadingPoint> points;
  final String period;
  final double? thresholdLow;
  final double? thresholdHigh;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Chưa có số đo trong khoảng này', style: TextStyle(color: AppColors.textSecondary)),
        ),
      );
    }
    final fmt = period == '1d' ? DateFormat('HH:mm') : DateFormat('dd/MM');
    var low = points.first, high = points.first;
    for (final p in points) {
      if (p.min < low.min) low = p;
      if (p.max > high.max) high = p;
    }
    String at(double v, DateTime t) => '${formatSensorNumber(v)} lúc ${fmt.format(t)}';
    return Semantics(container: true, image: true, label: [
      'Biểu đồ số đo từ ${fmt.format(points.first.t)} đến ${fmt.format(points.last.t)}',
      'mới nhất ${formatSensorNumber(points.last.avg)}',
      'thấp nhất ${at(low.min, low.t)}',
      'cao nhất ${at(high.max, high.t)}',
      if (thresholdLow != null) 'ngưỡng thấp ${formatSensorNumber(thresholdLow!)}',
      if (thresholdHigh != null) 'ngưỡng cao ${formatSensorNumber(thresholdHigh!)}',
    ].join(', '), child: SizedBox(
      height: height,
      child: CustomPaint(
        size: Size.infinite,
        painter: _LinePainter(
          points: points,
          low: thresholdLow,
          high: thresholdHigh,
          label: (t) => fmt.format(t),
        ),
      ),
    ));
  }
}

/// Trục của biểu đồ cảm biến: mốc tròn (1, 2, 5, 10, 20, 50…) và tối đa năm khoảng,
/// để ước lượng được giá trị trên đường. Trước đây trục ghi 46,8 / 64,9 / 83.
({double min, double max, double step}) sensorAxis(double lo, double hi) {
  var step = 1.0;
  for (final m in _steps()) {
    step = m;
    if ((hi / m).ceil() - (lo / m).floor() <= 5) break;
  }
  final min = (lo / step).floor() * step;
  var max = (hi / step).ceil() * step;
  if (max <= min) max = min + step;
  return (min: min, max: max, step: step);
}

Iterable<double> _steps() sync* {
  for (var p = 1.0; ; p *= 10) {
    yield p;
    yield 2 * p;
    yield 5 * p;
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.points, required this.low, required this.high, required this.label});
  final List<ReadingPoint> points;
  final double? low;
  final double? high;
  final String Function(DateTime) label;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 40.0, bottom = 20.0, top = 8.0;
    final w = size.width - left;
    final h = size.height - bottom - top;
    var lo = points.map((p) => p.min).reduce(math.min);
    var hi = points.map((p) => p.max).reduce(math.max);
    for (final t in [low, high]) {
      if (t != null) {
        lo = math.min(lo, t);
        hi = math.max(hi, t);
      }
    }
    final axis = sensorAxis(lo, hi);
    lo = axis.min;
    hi = axis.max;
    final t0 = points.first.t.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.t.millisecondsSinceEpoch.toDouble();
    double x(DateTime t) => left + (t1 == t0 ? w / 2 : (t.millisecondsSinceEpoch - t0) / (t1 - t0) * w);
    double y(double v) => top + (hi - v) / (hi - lo) * h;

    final text = TextPainter(textDirection: TextDirection.ltr);
    void drawText(String s, Offset o, {bool right = false}) {
      text.text = TextSpan(text: s, style: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.chart, color: AppColors.textSecondary));
      text.layout();
      text.paint(canvas, right ? o - Offset(text.width, text.height / 2) : o);
    }

    final grid = Paint()
      ..color = AppColors.outline
      ..strokeWidth = 1;
    for (var v = lo; v <= hi + axis.step / 2; v += axis.step) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), grid);
      drawText(formatSensorNumber(v), Offset(left - 4, y(v)), right: true);
    }
    for (final t in [low, high]) {
      if (t == null) continue;
      final p = Paint()
        ..color = AppColors.warning
        ..strokeWidth = 1;
      for (var dx = left; dx < size.width; dx += 8) {
        canvas.drawLine(Offset(dx, y(t)), Offset(math.min(dx + 4, size.width), y(t)), p);
      }
    }

    final band = Path();
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      i == 0 ? band.moveTo(x(p.t), y(p.max)) : band.lineTo(x(p.t), y(p.max));
    }
    for (final p in points.reversed) {
      band.lineTo(x(p.t), y(p.min));
    }
    band.close();
    canvas.drawPath(band, Paint()..color = AppColors.secondary.withValues(alpha: 0.15));

    final line = Path();
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      i == 0 ? line.moveTo(x(p.t), y(p.avg)) : line.lineTo(x(p.t), y(p.avg));
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.primary,
    );
    if (points.length == 1) {
      canvas.drawCircle(Offset(x(points.first.t), y(points.first.avg)), 3, Paint()..color = AppColors.primary);
    }

    drawText(label(points.first.t), Offset(left, size.height - bottom + 4));
    text.text = TextSpan(text: label(points.last.t), style: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.chart, color: AppColors.textSecondary));
    text.layout();
    text.paint(canvas, Offset(size.width - text.width, size.height - bottom + 4));
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.points != points || old.low != low || old.high != high;
}

IconData sensorIcon(String type) => switch (type) {
  SensorType.soilMoisture => Icons.water_drop_outlined,
  SensorType.soilTemp => Icons.grass,
  SensorType.airTemp => Icons.thermostat,
  SensorType.airHumidity => Icons.cloud_outlined,
  SensorType.rain => Icons.umbrella_outlined,
  _ => Icons.sensors,
};

class SensorTile extends StatelessWidget {
  const SensorTile({super.key, required this.sensor, this.onTap});
  final IotSensor sensor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = sensor;
    final sub = [
      if (s.isSoil) s.uncalibrated ? 'Chưa hiệu chuẩn' : s.thresholdLabel,
      timeAgo(s.lastReadingAt),
    ].join(' · ');
    return AppTile(
      margin: AppTile.inset,
      onTap: onTap,
      leading: Icon(sensorIcon(s.type), color: s.stale ? AppColors.textSecondary : AppColors.primary),
      title: Text(s.name),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(sub),
        if (s.isSoil) ...[const SizedBox(height: 4), LevelBadge(level: s.level, stale: s.stale)],
      ]),
      trailing: Text(
        s.valueLabel,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: AppText.titleSmall,
          color: s.stale ? AppColors.textSecondary : AppColors.textPrimary,
        ),
      ),
    );
  }
}
