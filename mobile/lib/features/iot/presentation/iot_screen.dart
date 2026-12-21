import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/soft_widgets.dart';

import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../guest/presentation/account_required.dart';
import '../../guest/presentation/guest_providers.dart';
import '../data/iot_repository.dart';
import '../data/irrigation_repository.dart';
import '../domain/iot.dart';
import 'iot_widgets.dart';
import 'irrigation_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/chip_scroll_row.dart';

/// Tab IoT (WF-13 Giám sát cảm biến). Khi trang trại chưa có thiết bị: màn "Kết nối thiết bị".
class IotScreen extends ConsumerStatefulWidget {
  const IotScreen({super.key, this.orchardId});
  final String? orchardId;

  @override
  ConsumerState<IotScreen> createState() => _IotScreenState();
}

class _IotScreenState extends ConsumerState<IotScreen> {
  String? _orchardId;

  @override
  void initState() {
    super.initState();
    _orchardId = widget.orchardId;
  }

  @override
  void didUpdateWidget(IotScreen old) {
    super.didUpdateWidget(old);
    if (widget.orchardId != null && widget.orchardId != old.orchardId) _orchardId = widget.orchardId;
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(isGuestProvider)) return const AccountRequiredView(feature: 'Cảm biến và máy bơm');
    final farm = ref.watch(currentFarmProvider);
    final async = ref.watch(iotOverviewProvider);
    // Giữ kết nối trực tiếp khi tab IoT đang mở.
    ref.watch(iotLiveProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Message(icon: Icons.error_outline, text: 'Không tải được dữ liệu cảm biến.\n$e'),
      data: (c) {
        if (c == null) {
          return const _Message(icon: Icons.cloud_off, text: 'Cần kết nối mạng để xem dữ liệu cảm biến lần đầu.');
        }
        final ov = c.value;
        if (ov.devices.isEmpty) return ConnectDeviceView(canManage: canManageFarm(farm.role));
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(zonesProvider);
            return ref.refresh(iotOverviewProvider.future);
          },
          child: _Monitor(
            cached: c,
            orchardId: _orchardId ?? (ov.orchards.isEmpty ? null : ov.orchards.first.orchardId),
            canManage: canManageFarm(farm.role),
            onOrchard: (id) => setState(() => _orchardId = id),
          ),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 48, color: AppColors.textSecondary),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
      ]),
    ),
  );
}

class _Monitor extends ConsumerWidget {
  const _Monitor({required this.cached, required this.orchardId, required this.canManage, required this.onOrchard});
  final Cached<IotOverview> cached;
  final String? orchardId;
  final bool canManage;
  final ValueChanged<String> onOrchard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ov = cached.value;
    final summary = orchardId == null ? null : ov.orchard(orchardId!);
    final sensors = ov.sensors.where((s) => orchardId == null ? s.orchardId == null : s.orchardId == orchardId).toList();
    final unassigned = ov.sensors.where((s) => s.orchardId == null).toList();
    final alerts = ov.alerts.where((a) => a.orchardId == orchardId).toList();
    final offline = ov.devices.where((d) => !d.online).toList();
    final soil = sensors.where((s) => s.isSoil).toList();
    final chartSensor = soil.isEmpty ? null : soil.firstWhere((s) => !s.stale, orElse: () => soil.first);
    final updated = DateFormat('HH:mm dd/MM/yyyy').format(cached.fetchedAt);

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      Row(children: [
        Expanded(
          child: Text('Giám sát cảm biến',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        ),
        IconButton(
          tooltip: 'Thiết bị',
          onPressed: () => context.push('/iot/devices'),
          icon: const Icon(Icons.settings_input_antenna),
        ),
      ]),
      if (ov.orchards.length > 1)
        ChipScrollRow(children: [
          for (final o in ov.orchards)
            ChoiceChip(
              label: Text(o.orchardName),
              selected: o.orchardId == orchardId,
              onSelected: (_) => onOrchard(o.orchardId),
            ),
        ]),
      if (cached.stale)
        Card(
          color: AppColors.warning.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Đang mất mạng. Số liệu tải lúc $updated, không phải số đo hiện tại.'),
          ),
        ),
      SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(summary?.orchardName ?? 'Chưa gán vườn',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              Text('${ov.devicesOnline} trực tuyến · ${ov.devicesOffline} mất kết nối',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
            Text('Cập nhật: $updated', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Center(
              child: MoistureGauge(
                value: summary?.soilMoisture,
                level: summary?.level ?? SensorLevel.unknown,
                stale: summary?.stale ?? true,
                range: _range(soil),
              ),
            ),
            if (summary != null && summary.soilMoisture != null)
              Center(child: LevelBadge(level: summary.level, stale: summary.stale, label: summary.levelLabel)),
            if (summary?.soilMoisture == null && soil.isNotEmpty)
              Center(
                child: Text(
                  soil.every((s) => s.uncalibrated) ? 'Cảm biến độ ẩm chưa hiệu chuẩn' : 'Chưa có số đo mới',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
          ]),
      ),
      // Ba ô số đo phụ như mockup: nhiệt độ, độ ẩm không khí, mưa hôm nay.
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, m) in [
              (Icons.thermostat, 'Nhiệt độ', summary?.airTemp == null ? '—' : '${formatSensorNumber(summary!.airTemp!)}°C', const Color(0xFFE5533D)),
              (Icons.water_drop_outlined, 'Độ ẩm KK', summary?.airHumidity == null ? '—' : '${formatSensorNumber(summary!.airHumidity!)}%', const Color(0xFF3D8BD9)),
              (Icons.umbrella_outlined, 'Mưa hôm nay', summary?.rainToday == null ? '—' : '${formatSensorNumber(summary!.rainToday!)} mm', const Color(0xFF3D8BD9)),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: SoftCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(m.$1, color: m.$4, size: 22),
                    const SizedBox(height: 4),
                    Text(m.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    FittedBox(child: Text(m.$3, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
      IrrigationSection(orchardId: orchardId, devices: ov.devices),
      for (final a in alerts)
        AppTile(
          tileColor: AppColors.warning.withValues(alpha: 0.12),
          leading: const Icon(Icons.warning_amber, color: AppColors.warning),
          title: Text(a.message),
          subtitle: Text('Từ ${DateFormat('HH:mm dd/MM').format(a.openedAt)}'),
          onTap: () => context.push('/iot/sensors/${a.sensorId}'),
        ),
      if (chartSensor != null)
        Card(
          child: InkWell(
            onTap: () => context.push('/iot/sensors/${chartSensor.id}'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text('Biểu đồ ${chartSensor.name.toLowerCase()} · 24 giờ',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ]),
                const SizedBox(height: 8),
                _MiniHistory(sensor: chartSensor),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 8),
      const _SectionTitle('CẢM BIẾN'),
      Card(
        child: Column(children: [
          if (sensors.isEmpty)
            const ListTile(title: Text('Vườn này chưa có cảm biến gửi số đo.')),
          for (final s in sensors) SensorTile(sensor: s, onTap: () => context.push('/iot/sensors/${s.id}')),
        ]),
      ),
      if (unassigned.isNotEmpty && orchardId != null) ...[
        const _SectionTitle('CHƯA GÁN VƯỜN'),
        Card(
          child: Column(children: [
            for (final s in unassigned) SensorTile(sensor: s, onTap: () => context.push('/iot/sensors/${s.id}')),
          ]),
        ),
      ],
      if (offline.isNotEmpty) ...[
        const _SectionTitle('THIẾT BỊ MẤT KẾT NỐI'),
        Card(
          child: Column(children: [
            for (final d in offline)
              AppTile(
                margin: AppTile.inset,
                leading: const Icon(Icons.cloud_off, color: AppColors.error),
                title: Text(d.name),
                subtitle: Text('Cập nhật ${timeAgo(d.lastSeenAt)} · số đo cũ, không dùng để tưới'),
                onTap: () => context.push('/iot/devices/${d.id}'),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// Ngưỡng mong muốn của cảm biến độ ẩm đầu tiên có đặt ngưỡng, ví dụ "60–80%".
String? _range(List<IotSensor> soil) {
  final s = soil.where((s) => s.thresholdLow != null && s.thresholdHigh != null).firstOrNull;
  if (s == null) return null;
  return '${formatSensorNumber(s.thresholdLow!)}–${formatSensorNumber(s.thresholdHigh!)}%';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.5)),
  );
}

class _MiniHistory extends ConsumerWidget {
  const _MiniHistory({required this.sensor});
  final IotSensor sensor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(sensorHistoryProvider((sensorId: sensor.id, period: '1d')));
    return h.when(
      loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
      error: (_, _) => const SizedBox(height: 120, child: Center(child: Text('Không tải được biểu đồ'))),
      data: (c) => SensorLineChart(
        points: c?.value.points ?? const [],
        period: '1d',
        height: 120,
        thresholdLow: c?.value.usesRaw == true ? null : sensor.thresholdLow,
        thresholdHigh: c?.value.usesRaw == true ? null : sensor.thresholdHigh,
      ),
    );
  }
}

/// Màn khi trang trại chưa có thiết bị. Không hiển thị số đo mẫu (ADR-018).
class ConnectDeviceView extends StatelessWidget {
  const ConnectDeviceView({super.key, required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Lắp bộ điều khiển và cảm biến độ ẩm đất tại vườn.',
      'Cấp nguồn và kết nối Wi-Fi hoặc 4G cho thiết bị.',
      'Thêm thiết bị vào trang trại bằng số serial và mã kích hoạt trên vỏ hộp.',
      'Gán thiết bị cho vườn hoặc khu vực cần theo dõi.',
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      const Icon(Icons.sensors, size: 64, color: AppColors.primary),
      const SizedBox(height: 12),
      Text('Kết nối thiết bị',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text(
        'Theo dõi độ ẩm đất, nhiệt độ và điều khiển tưới cho từng vườn khi '
        'trang trại có thiết bị AgriFarm.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Các bước lắp đặt', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.primary,
                    child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(steps[i])),
                ]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      if (canManage)
        FilledButton.icon(
          onPressed: () => context.push('/iot/devices/new'),
          icon: const Icon(Icons.add),
          label: const Text('Thêm thiết bị'),
        )
      else
        const Text('Chủ trang trại thêm thiết bị trong mục này.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
    ]);
  }
}
