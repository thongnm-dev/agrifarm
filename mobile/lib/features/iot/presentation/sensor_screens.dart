import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../data/iot_repository.dart';
import '../domain/iot.dart';
import 'device_screens.dart';
import 'iot_widgets.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/form_widgets.dart';

String _err(Object e) => e is ApiException ? e.message : '$e';

const _periods = {'1d': '1 ngày', '7d': '7 ngày', '30d': '30 ngày'};

/// Lịch sử cảm biến: biểu đồ theo 1/7/30 ngày (WF-13 "Xem lịch sử cảm biến").
class SensorHistoryScreen extends ConsumerStatefulWidget {
  const SensorHistoryScreen({super.key, required this.sensorId});
  final String sensorId;

  @override
  ConsumerState<SensorHistoryScreen> createState() => _SensorHistoryScreenState();
}

class _SensorHistoryScreenState extends ConsumerState<SensorHistoryScreen> {
  String _period = '1d';

  @override
  Widget build(BuildContext context) {
    final manage = canManageFarm(ref.watch(currentFarmProvider).role);
    final history = sensorHistoryProvider((sensorId: widget.sensorId, period: _period));
    final async = ref.watch(history);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử cảm biến'),
        actions: [
          if (manage)
            IconButton(
              tooltip: 'Cài đặt cảm biến',
              onPressed: () => context.push('/iot/sensors/${widget.sensorId}/settings'),
              icon: const Icon(Icons.tune),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'lịch sử cảm biến', error: e, onRetry: () => ref.refresh(history.future)),
        data: (c) {
          if (c == null) return LoadError(what: 'lịch sử cảm biến', error: null, onRetry: () => ref.refresh(history.future));
          final h = c.value;
          final s = h.sensor;
          final pts = h.points;
          final unit = h.usesRaw ? '' : s.unit;
          String fmt(double v) => '${formatSensorNumber(v)}$unit';
          return ListView(padding: pagePadding(context), children: [
            Text(s.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            Text(
              [s.deviceName, if (s.orchardName != null) s.orchardName!, s.channel].join(' · '),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(s.valueLabel, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              if (s.isSoil) LevelBadge(level: s.level, stale: s.stale),
              Text(timeAgo(s.lastReadingAt), style: const TextStyle(color: AppColors.textSecondary)),
            ]),
            if (h.usesRaw)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Cảm biến chưa hiệu chuẩn: biểu đồ hiển thị giá trị thô, chưa phải độ ẩm thể tích (VWC %).',
                  style: TextStyle(color: AppColors.warningText),
                ),
              ),
            if (c.stale)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Đang mất mạng, dữ liệu tải lúc ${DateFormat('HH:mm dd/MM').format(c.fetchedAt)}.',
                    style: const TextStyle(color: AppColors.warningText)),
              ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [for (final e in _periods.entries) ButtonSegment(value: e.key, label: OneLineLabel(e.value))],
              selected: {_period},
              onSelectionChanged: (v) => setState(() => _period = v.first),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SensorLineChart(
                  points: pts,
                  period: _period,
                  height: 220,
                  thresholdLow: h.usesRaw ? null : s.thresholdLow,
                  thresholdHigh: h.usesRaw ? null : s.thresholdHigh,
                ),
              ),
            ),
            if (pts.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    _Stat('Thấp nhất', fmt(pts.map((p) => p.min).reduce((a, b) => a < b ? a : b))),
                    _Stat('Trung bình', fmt(pts.map((p) => p.avg).reduce((a, b) => a + b) / pts.length)),
                    _Stat('Cao nhất', fmt(pts.map((p) => p.max).reduce((a, b) => a > b ? a : b))),
                  ]),
                ),
              ),
            if (s.isSoil && !h.usesRaw)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(s.thresholdLabel, style: const TextStyle(color: AppColors.textSecondary)),
              ),
          ]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(children: [
      FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    ]),
  );
}

/// Cài đặt cảm biến: tên, vị trí riêng, ngưỡng cảnh báo, hiệu chuẩn 2 điểm (độ ẩm đất).
/// App không gợi ý ngưỡng tưới (ADR-009 quy tắc 1): chủ vườn tự nhập.
class SensorSettingsScreen extends ConsumerStatefulWidget {
  const SensorSettingsScreen({super.key, required this.sensorId});
  final String sensorId;

  @override
  ConsumerState<SensorSettingsScreen> createState() => _SensorSettingsScreenState();
}

class _SensorSettingsScreenState extends ConsumerState<SensorSettingsScreen> {
  final _name = TextEditingController();
  final _low = TextEditingController();
  final _high = TextEditingController();
  final _staleMin = TextEditingController();
  final _rawDry = TextEditingController();
  final _vwcDry = TextEditingController();
  final _rawWet = TextEditingController();
  final _vwcWet = TextEditingController();
  bool _ownLocation = false;
  String? _orchardId;
  String? _blockId;
  bool _loaded = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _low, _high, _staleMin, _rawDry, _vwcDry, _rawWet, _vwcWet]) {
      c.dispose();
    }
    super.dispose();
  }

  String _num(double? v) => v == null ? '' : formatSensorNumber(v).replaceAll('.', '');

  void _load(IotSensor s) {
    _loaded = true;
    _name.text = s.name;
    _low.text = _num(s.thresholdLow);
    _high.text = _num(s.thresholdHigh);
    _staleMin.text = '${(s.staleAfterSec / 60).round()}';
    _ownLocation = s.ownLocation;
    _orchardId = s.ownLocation ? s.orchardId : null;
    _blockId = s.ownLocation ? s.blockId : null;
    final cal = s.calibration;
    if (cal != null) {
      _rawDry.text = _num(cal.rawDry);
      _vwcDry.text = _num(cal.vwcDry);
      _rawWet.text = _num(cal.rawWet);
      _vwcWet.text = _num(cal.vwcWet);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final low = _low.text.trim().isEmpty ? null : parseDecimalInput(_low.text);
    final high = _high.text.trim().isEmpty ? null : parseDecimalInput(_high.text);
    if ((_low.text.trim().isNotEmpty && low == null) || (_high.text.trim().isNotEmpty && high == null)) {
      _snack('Ngưỡng không hợp lệ');
      return;
    }
    if (low != null && high != null && double.parse(low) >= double.parse(high)) {
      _snack('Ngưỡng thấp phải nhỏ hơn ngưỡng cao');
      return;
    }
    if (_ownLocation && _orchardId == null) {
      _snack('Chọn vườn đặt cảm biến');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(iotRepositoryProvider)
          .updateSensor(
            ref.read(currentFarmProvider).id,
            widget.sensorId,
            name: _name.text.trim().isEmpty ? null : _name.text.trim(),
            thresholdLow: low,
            thresholdHigh: high,
            staleAfterMin: int.tryParse(_staleMin.text.trim()),
            orchardId: _ownLocation ? _orchardId : null,
            blockId: _ownLocation ? _blockId : null,
          );
      ref.invalidate(iotOverviewProvider);
      if (mounted) _snack('Đã lưu cài đặt cảm biến');
    } catch (e) {
      if (mounted) _snack(_err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _calibrate() async {
    final vals = [_rawDry, _vwcDry, _rawWet, _vwcWet].map((c) => parseDecimalInput(c.text)).toList();
    if (vals.any((v) => v == null)) {
      _snack('Nhập đủ 4 giá trị hiệu chuẩn');
      return;
    }
    setState(() => _busy = true);
    try {
      final s = await ref
          .read(iotRepositoryProvider)
          .calibrate(
            ref.read(currentFarmProvider).id,
            widget.sensorId,
            rawDry: vals[0]!,
            vwcDry: vals[1]!,
            rawWet: vals[2]!,
            vwcWet: vals[3]!,
          );
      ref.invalidate(iotOverviewProvider);
      if (mounted) _snack('Đã lưu hiệu chuẩn phiên bản ${s.calibrationVersion}. Độ ẩm hiện tại: ${s.valueLabel}');
    } catch (e) {
      if (mounted) _snack(_err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(iotOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt cảm biến')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'cảm biến', error: e, onRetry: () => ref.refresh(iotOverviewProvider.future)),
        data: (c) {
          final s = c?.value.sensors.where((x) => x.id == widget.sensorId).firstOrNull;
          if (s == null) return const Center(child: Text('Không tìm thấy cảm biến'));
          if (!_loaded) _load(s);
          final unit = s.unit;
          return ScrollWithActionBar(
            action: FilledButton(onPressed: _busy ? null : _save, child: const Text('Lưu cài đặt')),
            child: ListView(padding: pagePadding(context), children: [
            Text('${s.deviceName} · kênh ${s.channel}', style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Tên cảm biến')),
            const SizedBox(height: 16),
            const Text('Ngưỡng cảnh báo', style: TextStyle(fontWeight: FontWeight.w700)),
            const Text('Nhập theo kinh nghiệm canh tác của vườn. Để trống nếu không cần cảnh báo.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _low,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Thấp hơn', suffixText: unit),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _high,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Cao hơn', suffixText: unit),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _staleMin,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Coi là số đo cũ sau',
                suffixText: 'phút',
                helperText: 'Số đo cũ được làm mờ và không dùng để tưới.',
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Đặt ở vị trí khác thiết bị'),
              subtitle: const Text('Mặc định cảm biến thuộc vườn của thiết bị'),
              value: _ownLocation,
              onChanged: (v) => setState(() => _ownLocation = v),
            ),
            if (_ownLocation)
              LocationPicker(
                orchardId: _orchardId,
                blockId: _blockId,
                noneLabel: 'Chọn vườn',
                onChanged: (o, b) => setState(() {
                  _orchardId = o;
                  _blockId = b;
                }),
              ),
            if (s.isSoil) ...[
              const Divider(height: 40),
              Text('Hiệu chuẩn độ ẩm đất${s.calibrationVersion > 0 ? ' · phiên bản ${s.calibrationVersion}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Cắm đầu dò vào đất khô, đọc giá trị thô rồi nhập độ ẩm thể tích tương ứng; làm lại với đất bão hòa nước. '
                'Giá trị thô hiện tại: ${s.lastRaw == null ? '—' : formatSensorNumber(s.lastRaw!)} (${timeAgo(s.lastReadingAt)}).',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              _CalRow(label: 'Đất khô', raw: _rawDry, vwc: _vwcDry, current: s.lastRaw, onUseCurrent: _useCurrent),
              _CalRow(label: 'Đất ướt', raw: _rawWet, vwc: _vwcWet, current: s.lastRaw, onUseCurrent: _useCurrent),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _busy ? null : _calibrate, child: const Text('Lưu hiệu chuẩn')),
            ],
          ]));
        },
      ),
    );
  }

  void _useCurrent(TextEditingController c, double v) => setState(() => c.text = _num(v));
}

class _CalRow extends StatelessWidget {
  const _CalRow({required this.label, required this.raw, required this.vwc, required this.current, required this.onUseCurrent});
  final String label;
  final TextEditingController raw;
  final TextEditingController vwc;
  final double? current;
  final void Function(TextEditingController, double) onUseCurrent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 64, child: Padding(padding: const EdgeInsets.only(top: 16), child: Text(label))),
      Expanded(
        child: TextField(
          controller: raw,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Giá trị thô',
            suffixIcon: current == null
                ? null
                : IconButton(
                    tooltip: 'Dùng giá trị hiện tại',
                    icon: const Icon(Icons.download),
                    onPressed: () => onUseCurrent(raw, current!),
                  ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 96,
        child: TextField(
          controller: vwc,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'VWC', suffixText: '%'),
        ),
      ),
    ]),
  );
}
