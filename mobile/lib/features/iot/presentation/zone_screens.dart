import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/iot_repository.dart';
import '../data/irrigation_repository.dart';
import '../domain/iot.dart';
import '../domain/irrigation.dart';
import 'irrigation_widgets.dart';
import 'rule_screens.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<bool> _confirm(BuildContext context, String title, String body, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
          FilledButton(
            // Hộp này chỉ dùng cho thao tác xóa.
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

int? _parseInt(String s) => int.tryParse(s.trim());

// ---------------------------------------------------------------------------
// WF-14 Chi tiết vùng tưới
// ---------------------------------------------------------------------------

class ZoneDetailScreen extends ConsumerWidget {
  const ZoneDetailScreen({super.key, required this.zoneId});
  final String zoneId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(iotLiveProvider);
    final async = ref.watch(zoneDetailProvider(zoneId));
    final canControl = ref.watch(zonesProvider).value?.value.canControl ?? false;
    final zone = async.value?.value.zone;
    return Scaffold(
      appBar: AppBar(
        title: Text(zone?.name ?? 'Vùng tưới'),
        actions: [
          if (canControl && zone != null)
            IconButton(
              tooltip: 'Sửa vùng tưới',
              onPressed: () => context.push('/iot/zones/$zoneId/edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'vùng tưới', error: e, onRetry: () => ref.refresh(zoneDetailProvider(zoneId).future)),
        data: (c) {
          if (c == null) return LoadError(what: 'vùng tưới', error: null, onRetry: () => ref.refresh(zoneDetailProvider(zoneId).future));
          final d = c.value;
          final z = d.zone;
          return RefreshIndicator(
            onRefresh: () => ref.refresh(zoneDetailProvider(zoneId).future),
            child: ListView(padding: pagePadding(context, top: 8, bottom: 32), children: [
              if (c.stale)
                Card(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('Mất mạng: trạng thái lúc ${DateFormat('HH:mm dd/MM').format(c.fetchedAt)}, không bật/tắt được.'),
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(z.location, style: const TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    ZoneStatusChip(zone: z),
                    const SizedBox(height: 12),
                    _Row('Bộ điều khiển', '${z.deviceName}${z.deviceOnline ? '' : ' (mất kết nối)'}'),
                    _Row('Công tắc tủ điện', z.estop == true ? 'Dừng khẩn cấp' : (panelModeLabels[z.panelMode] ?? 'Chưa rõ')),
                    _Row('Máy bơm', '${z.pumpName} · ${z.pumpOn == true ? 'đang chạy' : z.pumpOn == false ? 'đang tắt' : 'chưa rõ'}'),
                    _Row('Van', '${z.valveChannel} · ${z.valveOpen == true ? 'đang mở' : z.valveOpen == false ? 'đang đóng' : 'chưa rõ'}'),
                    _Row('Độ ẩm đất',
                        z.soilMoisture == null ? 'Chưa có số đo' : '${formatSensorNumber(z.soilMoisture!)}% · ${timeAgo(z.moistureAt)}'),
                    _Row('Hôm nay', z.usedTodaySec == 0
                        ? 'Chưa tưới · tối đa ${formatDuration(z.dailyMaxSec)}, ${z.dailyMaxStarts} lần'
                        : '${formatDuration(z.usedTodaySec)} / ${formatDuration(z.dailyMaxSec)} · ${z.startsToday}/${z.dailyMaxStarts} lần'),
                    _Row('Tối đa mỗi lần', [formatDuration(z.maxRunSec), if (z.maxLiters != null) '${formatSensorNumber(z.maxLiters!)} L'].join(' · ')),
                    if (!z.canStart && !z.isRunning && z.blockedReason != null) ...[
                      const SizedBox(height: 8),
                      Text(z.blockedReason!, style: const TextStyle(color: AppColors.warningText)),
                    ],
                    if (canControl && !c.stale) ...[
                      const SizedBox(height: 16),
                      if (z.pending != null)
                        const Text('Đang chờ bộ điều khiển xác nhận lệnh…', style: TextStyle(color: AppColors.textSecondary))
                      else if (z.isRunning)
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                            onPressed: z.deviceOnline ? () => stopZoneFlow(context, ref, z) : null,
                            icon: const Icon(Icons.stop),
                            label: const Text('Dừng tưới'),
                          ),
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: z.canStart ? () => startZoneFlow(context, ref, z) : null,
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Bật tưới'),
                          ),
                        ),
                    ],
                  ]),
                ),
              ),
              ZoneRuleCard(zone: z, canControl: canControl && !c.stale),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Text('Lịch sử tưới', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Card(
                child: Column(children: [
                  if (d.runs.isEmpty) const ListTile(title: Text('Chưa có lần tưới nào.')),
                  for (final r in d.runs) RunTile(run: r),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 130, child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
      Expanded(child: Text(value)),
    ]),
  );
}

// ---------------------------------------------------------------------------
// Máy bơm
// ---------------------------------------------------------------------------

/// Danh sách máy bơm và vùng tưới (chỉ người có quyền điều khiển tưới mở được).
class PumpsScreen extends ConsumerWidget {
  const PumpsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pumps = ref.watch(pumpsProvider);
    final zones = ref.watch(zonesProvider).value?.value.zones ?? const <IrrigationZone>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Máy bơm và vùng tưới')),
      body: pumps.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'máy bơm và vùng tưới', error: e, onRetry: () => ref.refresh(pumpsProvider.future)),
        data: (items) => ListView(padding: pagePadding(context, top: 8, bottom: 96), children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text('Máy bơm', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          Card(
            child: Column(children: [
              if (items.isEmpty) const ListTile(title: Text('Chưa có máy bơm. Thêm máy bơm trước, rồi tạo vùng tưới.')),
              for (final p in items)
                AppTile(
                  margin: AppTile.inset,
                  leading: const Icon(Icons.water),
                  title: Text(p.name),
                  subtitle: Text('${p.deviceName} · ${p.channel} · tối đa ${p.maxOpenZones} vùng cùng lúc · '
                      '${formatDuration(p.maxRunSec)} mỗi lần'),
                  onTap: () => context.push('/iot/pumps/${p.id}/edit'),
                ),
              AppTile(
                margin: AppTile.inset,
                leading: const Icon(Icons.add),
                title: const Text('Thêm máy bơm'),
                onTap: () => context.push('/iot/pumps/new'),
              ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text('Vùng tưới', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          Card(
            child: Column(children: [
              if (zones.isEmpty && items.isEmpty)
                const ListTile(title: Text('Tạo vùng tưới sau khi đã thêm máy bơm.')),
              for (final z in zones)
                AppTile(
                  margin: AppTile.inset,
                  leading: const Icon(Icons.water_drop_outlined),
                  title: Text(z.name),
                  subtitle: Text('${z.location} · ${z.pumpName} · van ${z.valveChannel}'),
                  onTap: () => context.push('/iot/zones/${z.id}/edit'),
                ),
              if (items.isNotEmpty)
                AppTile(
                  margin: AppTile.inset,
                  leading: const Icon(Icons.add),
                  title: const Text('Thêm vùng tưới'),
                  onTap: () => context.push('/iot/zones/new'),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class PumpFormScreen extends ConsumerStatefulWidget {
  const PumpFormScreen({super.key, this.pumpId});
  final String? pumpId;

  @override
  ConsumerState<PumpFormScreen> createState() => _PumpFormScreenState();
}

class _PumpFormScreenState extends ConsumerState<PumpFormScreen> {
  final _name = TextEditingController();
  final _maxOpen = TextEditingController(text: '1');
  final _maxRun = TextEditingController(text: '60');
  final _flow = TextEditingController();
  String? _deviceId;
  String? _channel;
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _maxOpen, _maxRun, _flow]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(IrrigationPump p) {
    _loaded = true;
    _name.text = p.name;
    _maxOpen.text = '${p.maxOpenZones}';
    _maxRun.text = '${p.maxRunSec ~/ 60}';
    _flow.text = p.flowLpm == null ? '' : formatSensorNumber(p.flowLpm!);
    _deviceId = p.deviceId;
    _channel = p.channel;
  }

  Future<void> _save() async {
    if (_deviceId == null || _channel == null) {
      _snack(context, 'Chọn bộ điều khiển và đầu ra bơm');
      return;
    }
    setState(() => _saving = true);
    final farm = ref.read(currentFarmProvider);
    try {
      await ref.read(irrigationRepositoryProvider).savePump(
            farm.id,
            id: widget.pumpId,
            name: _name.text.trim(),
            deviceId: _deviceId!,
            channel: _channel!,
            maxOpenZones: _parseInt(_maxOpen.text) ?? 1,
            maxRunMin: _parseInt(_maxRun.text) ?? 60,
            flowLpm: _flow.text.trim().isEmpty ? null : _flow.text.trim().replaceAll(',', '.'),
          );
      ref.invalidate(pumpsProvider);
      ref.invalidate(zonesProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) _snack(context, irrigationError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await _confirm(context, 'Xóa máy bơm?', 'Chỉ xóa được khi không còn vùng tưới nào dùng máy bơm này.', 'Xóa');
    if (!ok || !mounted) return;
    final farm = ref.read(currentFarmProvider);
    try {
      await ref.read(irrigationRepositoryProvider).deletePump(farm.id, widget.pumpId!);
      ref.invalidate(pumpsProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) _snack(context, irrigationError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = (ref.watch(iotOverviewProvider).value?.value.devices ?? const <IotDevice>[])
        .where((d) => d.outputs.any((o) => o.isPump))
        .toList();
    if (widget.pumpId != null && !_loaded) {
      final p = ref.watch(pumpsProvider).value?.where((p) => p.id == widget.pumpId).firstOrNull;
      if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      _load(p);
    }
    final device = devices.where((d) => d.id == _deviceId).firstOrNull;
    final channels = device?.outputs.where((o) => o.isPump).map((o) => o.channel).toList() ?? const <String>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.pumpId == null ? 'Thêm máy bơm' : 'Sửa máy bơm'),
        actions: [
          if (widget.pumpId != null) IconButton(tooltip: 'Xóa', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(padding: pagePadding(context), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Tên máy bơm', hintText: 'Bơm giếng')),
        const SizedBox(height: 12),
        if (devices.isEmpty)
          const Text('Chưa có bộ điều khiển nào báo đầu ra bơm. Bật bộ điều khiển và chờ nó kết nối.',
              style: TextStyle(color: AppColors.warningText))
        else ...[
          DropdownButtonFormField<String>(
                  isExpanded: true,
            initialValue: device?.id,
            decoration: const InputDecoration(labelText: 'Bộ điều khiển'),
            items: [for (final d in devices) DropdownMenuItem(value: d.id, child: Text(d.name))],
            onChanged: (v) => setState(() {
              _deviceId = v;
              _channel = null;
            }),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
                  isExpanded: true,
            key: ValueKey('pump-ch-$_deviceId'),
            initialValue: channels.contains(_channel) ? _channel : null,
            decoration: const InputDecoration(labelText: 'Đầu ra bơm'),
            items: [for (final c in channels) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => _channel = v),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _maxOpen,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Số vùng được mở cùng lúc',
            helperText: 'Khóa liên động: app và bộ điều khiển không mở quá số vùng này trên một bơm',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _maxRun,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Bơm chạy tối đa mỗi lần (phút)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _flow,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Lưu lượng (lít/phút, tùy chọn)', helperText: 'Dùng để ước tính lượng nước khi đồng hồ nước chưa có'),
        ),
      ]),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu'))],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vùng tưới
// ---------------------------------------------------------------------------

class ZoneFormScreen extends ConsumerStatefulWidget {
  const ZoneFormScreen({super.key, this.zoneId});
  final String? zoneId;

  @override
  ConsumerState<ZoneFormScreen> createState() => _ZoneFormScreenState();
}

class _ZoneFormScreenState extends ConsumerState<ZoneFormScreen> {
  final _name = TextEditingController();
  final _maxRun = TextEditingController(text: '15');
  final _dailyMax = TextEditingController();
  final _dailyStarts = TextEditingController(text: '3');
  final _maxLiters = TextEditingController();
  String? _orchardId;
  String? _pumpId;
  String? _valve;
  final _blockIds = <String>{};
  final _sensorIds = <String>{};
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _maxRun, _dailyMax, _dailyStarts, _maxLiters]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(IrrigationZone z) {
    _loaded = true;
    _name.text = z.name;
    _maxRun.text = '${z.maxRunSec ~/ 60}';
    _dailyMax.text = '${z.dailyMaxSec ~/ 60}';
    _dailyStarts.text = '${z.dailyMaxStarts}';
    _maxLiters.text = z.maxLiters == null ? '' : formatSensorNumber(z.maxLiters!);
    _orchardId = z.orchardId;
    _pumpId = z.pumpId;
    _valve = z.valveChannel;
    _blockIds.addAll(z.blockIds);
    _sensorIds.addAll(z.sensorIds);
  }

  Future<void> _save() async {
    if (_orchardId == null || _pumpId == null || _valve == null) {
      _snack(context, 'Chọn vườn, máy bơm và van');
      return;
    }
    setState(() => _saving = true);
    final farm = ref.read(currentFarmProvider);
    try {
      await ref.read(irrigationRepositoryProvider).saveZone(
            farm.id,
            id: widget.zoneId,
            name: _name.text.trim(),
            orchardId: _orchardId!,
            blockIds: _blockIds.toList(),
            pumpId: _pumpId!,
            valveChannel: _valve!,
            maxRunMin: _parseInt(_maxRun.text) ?? 15,
            dailyMaxMin: _parseInt(_dailyMax.text) ?? 0,
            dailyMaxStarts: _parseInt(_dailyStarts.text) ?? 3,
            maxLiters: _maxLiters.text.trim().isEmpty ? null : _maxLiters.text.trim().replaceAll(',', '.'),
            sensorIds: _sensorIds.toList(),
          );
      ref.invalidate(zonesProvider);
      ref.invalidate(zoneDetailProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) _snack(context, irrigationError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await _confirm(context, 'Xóa vùng tưới?', 'Lịch sử tưới của vùng vẫn được giữ. Không xóa được khi vùng đang tưới.', 'Xóa');
    if (!ok || !mounted) return;
    final farm = ref.read(currentFarmProvider);
    try {
      await ref.read(irrigationRepositoryProvider).deleteZone(farm.id, widget.zoneId!);
      ref.invalidate(zonesProvider);
      if (mounted) context.go('/iot');
    } catch (e) {
      if (mounted) _snack(context, irrigationError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.zoneId != null && !_loaded) {
      final z = ref.watch(zonesProvider).value?.value.zones.where((z) => z.id == widget.zoneId).firstOrNull;
      if (z == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      _load(z);
    }
    final pumpsAsync = ref.watch(pumpsProvider);
    final pumps = pumpsAsync.value ?? const <IrrigationPump>[];
    final overview = ref.watch(iotOverviewProvider).value?.value;
    final orchards = (ref.watch(orchardsProvider).value ?? const []).where((o) => o.status != 'ARCHIVED').toList();
    final blocks = _orchardId == null ? const [] : ref.watch(blocksProvider(_orchardId!)).value ?? const [];
    final pump = pumps.where((p) => p.id == _pumpId).firstOrNull;
    final device = overview?.devices.where((d) => d.id == pump?.deviceId).firstOrNull;
    final valves = device?.outputs.where((o) => o.isValve).map((o) => o.channel).toList() ?? const <String>[];
    final soil = (overview?.sensors ?? const <IotSensor>[]).where((s) => s.isSoil && s.orchardId == _orchardId).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.zoneId == null ? 'Thêm vùng tưới' : 'Sửa vùng tưới'),
        actions: [
          if (widget.zoneId != null) IconButton(tooltip: 'Xóa', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(padding: pagePadding(context), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Tên vùng', hintText: 'Vùng tưới 1')),
        const SizedBox(height: 12),
        OrchardChipPicker(
          orchards: orchards,
          selectedId: orchards.any((o) => o.id == _orchardId) ? _orchardId : null,
          onChanged: (v) => setState(() {
            _orchardId = v;
            _blockIds.clear();
            _sensorIds.clear();
          }),
        ),
        if (blocks.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Khu vực trong vùng (bỏ trống nếu tưới cả vườn)', style: TextStyle(color: AppColors.textSecondary)),
          ChipScrollRow(children: [
            for (final b in blocks)
              FilterChip(
                label: Text(b.name),
                selected: _blockIds.contains(b.id),
                onSelected: (on) => setState(() => on ? _blockIds.add(b.id) : _blockIds.remove(b.id)),
              ),
          ]),
        ],
        const SizedBox(height: 12),
        // Tải lỗi khác với chưa có: báo nhầm "chưa có máy bơm" làm người dùng đi thêm máy bơm trùng.
        if (pumpsAsync.hasError && pumps.isEmpty)
          LoadError(
            what: 'danh sách máy bơm',
            error: pumpsAsync.error,
            onRetry: () => ref.refresh(pumpsProvider.future),
            compact: true,
          )
        else
        DropdownButtonFormField<String>(
                  isExpanded: true,
          initialValue: pumps.any((p) => p.id == _pumpId) ? _pumpId : null,
          // Không có máy bơm thì ô bị khóa: nói rõ lý do và chỗ thêm, thay vì để ô xám không giải thích.
          decoration: InputDecoration(
            labelText: 'Máy bơm',
            helperText: pumps.isEmpty && !pumpsAsync.isLoading ? 'Chưa có máy bơm. Thêm ở Tưới › Máy bơm và vùng tưới trước.' : null,
            helperStyle: pumps.isEmpty ? const TextStyle(color: AppColors.warningText) : null,
          ),
          items: [for (final p in pumps) DropdownMenuItem(value: p.id, child: Text('${p.name} · ${p.deviceName}'))],
          onChanged: (v) => setState(() {
            _pumpId = v;
            _valve = null;
          }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
                  isExpanded: true,
          key: ValueKey('valve-$_pumpId'),
          initialValue: valves.contains(_valve) ? _valve : null,
          decoration: const InputDecoration(labelText: 'Van', helperText: 'Van phải nằm trên cùng bộ điều khiển với máy bơm'),
          items: [for (final v in valves) DropdownMenuItem(value: v, child: Text(v))],
          onChanged: (v) => setState(() => _valve = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _maxRun,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Tưới tối đa mỗi lần (phút)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dailyMax,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Tổng thời gian tối đa mỗi ngày (phút)', helperText: 'Bỏ trống: gấp 3 lần mỗi lần tưới'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dailyStarts,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Số lần bật tối đa mỗi ngày'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _maxLiters,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Nước tối đa mỗi lần (lít)', helperText: 'Không bắt buộc'),
        ),
        if (soil.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Cảm biến độ ẩm của vùng', style: TextStyle(color: AppColors.textSecondary)),
          for (final s in soil)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _sensorIds.contains(s.id),
              title: Text(s.name),
              subtitle: Text(s.deviceName),
              onChanged: (on) => setState(() => on == true ? _sensorIds.add(s.id) : _sensorIds.remove(s.id)),
            ),
        ],
      ]),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu'))],
      ),
    );
  }
}
