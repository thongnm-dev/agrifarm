import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../data/iot_repository.dart';
import '../data/irrigation_repository.dart';
import '../domain/iot.dart';
import '../domain/irrigation.dart';
import 'rule_screens.dart';
import '../../../core/widgets/app_tile.dart';

String irrigationError(Object e) {
  if (e is ApiException && e.isNetwork) return 'Không có mạng. Lệnh tưới không được gửi và không tự gửi lại sau.';
  return e is ApiException ? e.message : '$e';
}

/// Nút nằm trong hàng hoặc hộp thoại: theme mặc định cho nút rộng hết màn hình.
const _inline = Size(80, 40);

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

void _refreshIrrigation(WidgetRef ref) {
  ref.invalidate(zonesProvider);
  ref.invalidate(zoneDetailProvider);
  ref.invalidate(iotOverviewProvider);
}

/// Hỏi thời gian tưới rồi gửi lệnh bật. Chỉ báo "Đang tưới" khi bộ điều khiển đã xác nhận.
Future<void> startZoneFlow(BuildContext context, WidgetRef ref, IrrigationZone zone) async {
  final minutes = await showDialog<int>(context: context, builder: (_) => StartZoneDialog(zone: zone));
  if (minutes == null || !context.mounted) return;
  final farm = ref.read(currentFarmProvider);
  final repo = ref.read(irrigationRepositoryProvider);
  await _sendAndTrack(
    context,
    ref,
    send: () => repo.start(farm.id, zone.id, durationMin: minutes),
    waiting: 'Đang gửi lệnh bật ${zone.name}…',
    done: 'Đã bật ${zone.name}, tự tắt sau $minutes phút.',
    failed: 'Bộ điều khiển không bật ${zone.name}',
  );
}

Future<void> stopZoneFlow(BuildContext context, WidgetRef ref, IrrigationZone zone) async {
  final farm = ref.read(currentFarmProvider);
  final repo = ref.read(irrigationRepositoryProvider);
  await _sendAndTrack(
    context,
    ref,
    send: () => repo.stop(farm.id, zone.id),
    waiting: 'Đang gửi lệnh dừng ${zone.name}…',
    done: 'Đã dừng ${zone.name}.',
    failed: 'Chưa dừng được ${zone.name}',
  );
}

/// "Dừng tất cả" gửi lệnh đóng mọi van và tắt bơm. Không phải nút dừng khẩn cấp: nút vật lý ở tủ điện mới là dừng khẩn cấp.
Future<void> stopAllFlow(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Dừng tất cả vùng đang tưới?'),
      content: const Text(
        'App gửi lệnh đóng mọi van và tắt bơm tới các bộ điều khiển đang trực tuyến. '
        'Khi có sự cố nguy hiểm, nhấn nút dừng khẩn cấp ở tủ điện.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: _inline),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Dừng tất cả'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final farm = ref.read(currentFarmProvider);
  try {
    final cmds = await ref.read(irrigationRepositoryProvider).stopAll(farm.id);
    if (context.mounted) {
      _snack(context, cmds.isEmpty ? 'Không có bộ điều khiển nào trực tuyến để nhận lệnh.' : 'Đã gửi lệnh dừng tới ${cmds.length} bộ điều khiển.');
    }
  } catch (e) {
    if (context.mounted) _snack(context, irrigationError(e));
  } finally {
    _refreshIrrigation(ref);
  }
}

Future<void> _sendAndTrack(
  BuildContext context,
  WidgetRef ref, {
  required Future<IrrigationCommand> Function() send,
  required String waiting,
  required String done,
  required String failed,
}) async {
  final farm = ref.read(currentFarmProvider);
  final repo = ref.read(irrigationRepositoryProvider);
  final result = await showDialog<Object>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CommandProgressDialog(
      text: waiting,
      run: () async => repo.waitForAck(farm.id, await send()),
    ),
  );
  _refreshIrrigation(ref);
  if (!context.mounted) return;
  final text = switch (result) {
    IrrigationCommand c when c.accepted => done,
    IrrigationCommand c when c.failed => '$failed: ${c.failureText}.',
    IrrigationCommand _ => 'Chưa nhận được xác nhận từ bộ điều khiển. Xem trạng thái trước khi gửi lại.',
    final Object e => irrigationError(e),
    null => null,
  };
  if (text != null) _snack(context, text);
}

/// Hộp chờ bộ điều khiển xác nhận lệnh; trả về lệnh đã có kết quả hoặc lỗi.
class CommandProgressDialog extends StatefulWidget {
  const CommandProgressDialog({super.key, required this.text, required this.run});
  final String text;
  final Future<IrrigationCommand> Function() run;

  @override
  State<CommandProgressDialog> createState() => _CommandProgressDialogState();
}

class _CommandProgressDialogState extends State<CommandProgressDialog> {
  @override
  void initState() {
    super.initState();
    widget.run().then(
      (c) => mounted ? Navigator.of(context).pop(c) : null,
      onError: (Object e) => mounted ? Navigator.of(context).pop(e) : null,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    content: Row(children: [
      const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
      const SizedBox(width: 16),
      Expanded(child: Text(widget.text)),
    ]),
  );
}

/// Chọn số phút tưới (không vượt giới hạn mỗi lần và phần còn lại trong ngày).
class StartZoneDialog extends StatefulWidget {
  const StartZoneDialog({super.key, required this.zone});
  final IrrigationZone zone;

  @override
  State<StartZoneDialog> createState() => _StartZoneDialogState();
}

class _StartZoneDialogState extends State<StartZoneDialog> {
  late final int _max = (widget.zone.remainingTodaySec ~/ 60).clamp(1, 240);
  late int _minutes = _max < 10 ? _max : 10;

  @override
  Widget build(BuildContext context) {
    final z = widget.zone;
    final presets = {5, 10, 15, 20, 30, 45, 60}.where((m) => m <= _max).toList();
    if (!presets.contains(_max)) presets.add(_max);
    return AlertDialog(
      title: Text('Bật tưới ${z.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Mở van ${z.name} rồi chạy ${z.pumpName}.'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in presets)
            ChoiceChip(label: Text('$m phút'), selected: m == _minutes, onSelected: (_) => setState(() => _minutes = m)),
        ]),
        const SizedBox(height: 12),
        Text(
          'Bộ điều khiển tự tắt sau $_minutes phút, kể cả khi mất mạng. '
          'Hôm nay còn ${formatDuration(z.remainingTodaySec)} cho vùng này.',
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: _inline),
          onPressed: () => Navigator.pop(context, _minutes),
          child: const Text('Bật tưới'),
        ),
      ],
    );
  }
}

/// Trạng thái hiện tại của vùng, theo đúng những gì bộ điều khiển báo.
class ZoneStatusChip extends StatelessWidget {
  const ZoneStatusChip({super.key, required this.zone, this.now});
  final IrrigationZone zone;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final (text, color) = zoneStatus(zone, now: now ?? DateTime.now());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }
}

(String, Color) zoneStatus(IrrigationZone z, {required DateTime now}) {
  if (!z.deviceOnline) return ('Mất kết nối', AppColors.error);
  if (z.pending != null) return (z.pending!.action == 'START' ? 'Đang gửi lệnh bật' : 'Đang gửi lệnh dừng', AppColors.warning);
  if (z.isRunning) {
    final end = z.running?.plannedEnd;
    if (end == null) return ('Đang tưới', AppColors.secondary);
    final left = end.difference(now).inSeconds;
    return (left > 0 ? 'Đang tưới · còn ${formatDuration(left)}' : 'Đang tưới', AppColors.secondary);
  }
  if (z.estop == true) return ('Dừng khẩn cấp', AppColors.error);
  return ('Đang tắt', AppColors.textSecondary);
}

/// Một dòng vùng tưới: trạng thái, độ ẩm, nút Bật / Dừng.
class ZoneTile extends ConsumerWidget {
  const ZoneTile({super.key, required this.zone, required this.canControl, required this.offline});
  final IrrigationZone zone;
  final bool canControl;
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final z = zone;
    final moisture = z.soilMoisture == null ? null : 'Độ ẩm ${formatSensorNumber(z.soilMoisture!)}%';
    return InkWell(
      onTap: () => context.push('/iot/zones/${z.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(children: [
          Icon(Icons.water_drop, color: z.isRunning ? AppColors.secondary : AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(z.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                [z.location, ?moisture, 'Hôm nay ${formatDuration(z.usedTodaySec)}'].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                ZoneStatusChip(zone: z),
                if (z.rule != null && z.rule!.enabled) RuleChip(rule: z.rule!),
              ]),
            ]),
          ),
          if (canControl && !offline) _ZoneAction(zone: z),
        ]),
      ),
    );
  }
}

class _ZoneAction extends ConsumerWidget {
  const _ZoneAction({required this.zone});
  final IrrigationZone zone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (zone.pending != null) return const SizedBox.shrink();
    if (zone.isRunning) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, minimumSize: _inline),
        onPressed: zone.deviceOnline ? () => stopZoneFlow(context, ref, zone) : null,
        child: const Text('Dừng'),
      );
    }
    return FilledButton(
      style: FilledButton.styleFrom(minimumSize: _inline),
      onPressed: zone.canStart ? () => startZoneFlow(context, ref, zone) : null,
      child: const Text('Bật'),
    );
  }
}

/// Cảnh báo tủ điện (công tắc không ở Tự động, dừng khẩn cấp) cho các bộ điều khiển.
class PanelWarnings extends StatelessWidget {
  const PanelWarnings({super.key, required this.devices});
  final List<IotDevice> devices;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (final d in devices.where((d) => d.isController && d.online)) {
      if (d.estop == true) {
        items.add(_warning(Icons.dangerous_outlined, AppColors.error,
            '${d.name}: nút dừng khẩn cấp đang được nhấn. Nhả nút ở tủ điện để tưới lại.'));
      } else if (d.panelMode != null && d.panelMode != 'AUTO') {
        items.add(_warning(Icons.pan_tool_outlined, AppColors.warning,
            '${d.name}: công tắc tủ điện ở vị trí ${panelModeLabels[d.panelMode] ?? d.panelMode}. App chỉ bật được khi ở Tự động.'));
      }
    }
    return Column(children: items);
  }

  Widget _warning(IconData icon, Color color, String text) => Card(
    color: color.withValues(alpha: 0.10),
    child: ListTile(leading: Icon(icon, color: color), title: Text(text, style: const TextStyle(fontSize: 14))),
  );
}

/// Khối "TƯỚI" trên tab IoT: các vùng của vườn đang chọn, nút dừng tất cả, lối vào cấu hình.
class IrrigationSection extends ConsumerWidget {
  const IrrigationSection({super.key, required this.orchardId, required this.devices});
  final String? orchardId;
  final List<IotDevice> devices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(zonesProvider);
    final c = async.value;
    if (c == null) return const SizedBox.shrink();
    final list = c.value;
    final zones = list.zones.where((z) => orchardId == null || z.orchardId == orchardId).toList();
    final controllers = devices.where((d) => d.isController).toList();
    if (controllers.isEmpty && list.zones.isEmpty) return const SizedBox.shrink();
    final anyRunning = list.zones.any((z) => z.isRunning);
    final updated = DateFormat('HH:mm').format(c.fetchedAt);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 0, 4),
        child: Row(children: [
          const Expanded(
            child: Text('TƯỚI',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.5)),
          ),
          if (list.canControl && anyRunning && !c.stale)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => stopAllFlow(context, ref),
              icon: const Icon(Icons.stop_circle_outlined, size: 18),
              label: const Text('Dừng tất cả'),
            ),
          IconButton(
            tooltip: 'Nhật ký tưới',
            onPressed: () => context.push('/iot/irrigation-log'),
            icon: const Icon(Icons.history),
          ),
          if (list.canControl)
            IconButton(
              tooltip: 'Máy bơm và vùng tưới',
              onPressed: () => context.push('/iot/pumps'),
              icon: const Icon(Icons.tune),
            ),
        ]),
      ),
      if (c.stale)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('Mất mạng: trạng thái lúc $updated, không bật/tắt được.',
              style: const TextStyle(fontSize: 12, color: AppColors.warning)),
        ),
      PanelWarnings(devices: controllers),
      for (final z in zones.where((z) => z.rule?.paused ?? false))
        AppTile(
          tileColor: AppColors.warning.withValues(alpha: 0.10),
          leading: const Icon(Icons.pause_circle_outline, color: AppColors.warning),
          title: Text('Tưới tự động ${z.name} đang tạm dừng'),
          subtitle: z.rule!.pausedDetail == null ? null : Text(z.rule!.pausedDetail!),
          onTap: () => context.push('/iot/zones/${z.id}'),
        ),
      Card(
        child: Column(children: [
          if (zones.isEmpty)
            ListTile(
              title: Text(list.zones.isEmpty ? 'Chưa thiết lập vùng tưới.' : 'Vườn này chưa có vùng tưới.'),
              subtitle: list.canControl ? const Text('Gán van của bộ điều khiển cho từng vùng để bật tưới từ app.') : null,
              trailing: list.canControl
                  ? TextButton(onPressed: () => context.push('/iot/zones/new'), child: const Text('Thêm vùng'))
                  : null,
            ),
          for (var i = 0; i < zones.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ZoneTile(zone: zones[i], canControl: list.canControl, offline: c.stale),
          ],
        ]),
      ),
      if (!list.canControl && zones.isNotEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text('Bạn chưa được cấp quyền điều khiển tưới. Chủ trang trại cấp trong mục Thành viên.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
    ]);
  }
}

/// Dòng lịch sử một lần tưới.
class RunTile extends StatelessWidget {
  const RunTile({super.key, required this.run, this.showZone = false});
  final IrrigationRun run;
  final bool showZone;

  @override
  Widget build(BuildContext context) {
    final r = run;
    final when = DateFormat('HH:mm dd/MM').format(r.startedAt);
    final dur = r.actualSec != null ? formatDuration(r.actualSec!) : (r.plannedSec != null ? 'dự kiến ${formatDuration(r.plannedSec!)}' : '');
    final liters = r.liters == null ? null : '${formatSensorNumber(r.liters!)} L';
    return ListTile(
      dense: true,
      leading: Icon(r.open ? Icons.water_drop : Icons.history, color: r.open ? AppColors.secondary : AppColors.textSecondary),
      title: Text([if (showZone) r.zoneName, when, dur, ?liters].where((s) => s.isNotEmpty).join(' · ')),
      subtitle: Text([
        runSourceLabels[r.source] ?? r.source,
        ?r.startedBy,
        runEndLabel(r.endReason),
      ].join(' · ')),
    );
  }
}

/// Bản đã tải có thể cũ khi mất mạng; dùng chung cho màn vùng tưới.
bool isStale(Cached<Object?>? c) => c?.stale ?? false;
