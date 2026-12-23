import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_widgets.dart';
import '../../orchard/presentation/orchard_chip_picker.dart';

import '../../../app/theme.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../data/iot_repository.dart';
import '../domain/iot.dart';
import 'iot_widgets.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

String _err(Object e) => e is ApiException ? e.message : '$e';

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Chọn vườn (và khu, nếu vườn cũ đang chia khu) để gán thiết bị hoặc cảm biến.
class LocationPicker extends ConsumerWidget {
  const LocationPicker({
    super.key,
    required this.orchardId,
    required this.blockId,
    required this.onChanged,
    this.noneLabel = 'Chưa gán vườn',
  });

  final String? orchardId;
  final String? blockId;
  final void Function(String? orchardId, String? blockId) onChanged;
  final String noneLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orchards = (ref.watch(orchardsProvider).value ?? const []).where((o) => o.status != 'ARCHIVED').toList();
    final blocks = orchardId == null ? const [] : ref.watch(blocksProvider(orchardId!)).value ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Chip giống các form ghi khác; "Chưa gán vườn" đứng đầu hàng.
      OrchardChipPicker(
        orchards: orchards,
        selectedId: orchards.any((o) => o.id == orchardId) ? orchardId : null,
        noneLabel: noneLabel,
        onChanged: (v) => onChanged(v, null),
      ),
      if (blocks.length > 1) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
                  isExpanded: true,
          key: ValueKey('blocks-$orchardId'),
          initialValue: blocks.any((b) => b.id == blockId) ? blockId : null,
          decoration: const InputDecoration(labelText: 'Khu vực (tùy chọn)'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Cả vườn')),
            for (final b in blocks) DropdownMenuItem(value: b.id, child: Text(b.name)),
          ],
          onChanged: (v) => onChanged(orchardId, v),
        ),
      ],
    ]);
  }
}

/// Danh sách thiết bị của trang trại.
class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = canManageFarm(ref.watch(currentFarmProvider).role);
    final async = ref.watch(iotOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thiết bị')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/iot/devices/new'),
              icon: const Icon(Icons.add),
              label: const Text('Thêm thiết bị'),
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'danh sách thiết bị', error: e, onRetry: () => ref.refresh(iotOverviewProvider.future)),
        data: (c) {
          final devices = c?.value.devices ?? const <IotDevice>[];
          if (devices.isEmpty) {
            return EmptyState(
              icon: Icons.sensors_outlined,
              title: 'Chưa có thiết bị',
              message: manage
                  ? 'Bấm "Thêm thiết bị" và nhập mã trên bộ điều khiển để xem độ ẩm đất và điều khiển tưới.'
                  : 'Chủ vườn thêm bộ điều khiển thì cảm biến và máy bơm sẽ hiện ở đây.',
            );
          }
          return ListView(padding: pagePadding(context, top: 8, bottom: 96), children: [
            for (final d in devices)
              AppTile(
                leading: Icon(Icons.memory, color: d.online ? AppColors.primary : AppColors.textSecondary),
                title: Text(d.name),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.location.isNotEmpty ? d.location : 'Chưa gán vườn'),
                  Text('${d.serial} · ${d.sensorCount} cảm biến'),
                  const SizedBox(height: 2),
                  OnlineDot(online: d.online),
                ]),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/iot/devices/${d.id}'),
              ),
          ]);
        },
      ),
    );
  }
}

/// Thêm thiết bị bằng serial và mã kích hoạt trên vỏ hộp.
class DeviceClaimScreen extends ConsumerStatefulWidget {
  const DeviceClaimScreen({super.key});

  @override
  ConsumerState<DeviceClaimScreen> createState() => _DeviceClaimScreenState();
}

class _DeviceClaimScreenState extends ConsumerState<DeviceClaimScreen> {
  final _form = GlobalKey<FormState>();
  final _serial = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  String? _orchardId;
  String? _blockId;
  bool _busy = false;

  @override
  void dispose() {
    _serial.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final farm = ref.read(currentFarmProvider);
    try {
      final d = await ref
          .read(iotRepositoryProvider)
          .claim(
            farm.id,
            serial: _serial.text.trim(),
            claimCode: _code.text.trim(),
            name: _name.text.trim().isEmpty ? null : _name.text.trim(),
            orchardId: _orchardId,
            blockId: _blockId,
          );
      ref.invalidate(iotOverviewProvider);
      if (!mounted) return;
      _snack(context, 'Đã thêm ${d.name}. Số đo sẽ hiện khi thiết bị kết nối.');
      context.pop();
    } catch (e) {
      if (mounted) _snack(context, _err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm thiết bị')),
      body: Form(
        key: _form,
        child: ListView(padding: pagePadding(context), children: [
          const Text('Nhập số serial và mã kích hoạt in trên vỏ hộp bộ điều khiển.',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _serial,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Số serial', hintText: 'AF-XXXXXXXX'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Nhập số serial' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Mã kích hoạt', hintText: 'XXXX-XXXX'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Nhập mã kích hoạt' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Tên thiết bị (tùy chọn)', hintText: 'Tủ điện vườn A'),
          ),
          const SizedBox(height: 12),
          LocationPicker(
            orchardId: _orchardId,
            blockId: _blockId,
            onChanged: (o, b) => setState(() {
              _orchardId = o;
              _blockId = b;
            }),
          ),
        ]),
      ),
      bottomNavigationBar: FormActionBar(
        children: [
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Đang thêm...' : 'Thêm thiết bị'),
          ),
        ],
      ),
    );
  }
}

/// Chi tiết thiết bị: đổi tên, gán vườn, danh sách cảm biến, gỡ khỏi trang trại.
class DeviceDetailScreen extends ConsumerStatefulWidget {
  const DeviceDetailScreen({super.key, required this.deviceId});
  final String deviceId;

  @override
  ConsumerState<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends ConsumerState<DeviceDetailScreen> {
  final _name = TextEditingController();
  String? _orchardId;
  String? _blockId;
  bool _loaded = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      _snack(context, 'Nhập tên thiết bị');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(iotRepositoryProvider)
          .updateDevice(
            ref.read(currentFarmProvider).id,
            widget.deviceId,
            name: _name.text.trim(),
            orchardId: _orchardId,
            blockId: _blockId,
          );
      ref.invalidate(iotOverviewProvider);
      if (mounted) _snack(context, 'Đã lưu');
    } catch (e) {
      if (mounted) _snack(context, _err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(IotDevice d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gỡ thiết bị?'),
        content: Text(
          '${d.name} sẽ không gửi số đo vào trang trại nữa. Lịch sử số đo vẫn được giữ. '
          'Có thể thêm lại bằng mã kích hoạt trên vỏ hộp.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gỡ thiết bị'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(iotRepositoryProvider).removeDevice(ref.read(currentFarmProvider).id, d.id);
      ref.invalidate(iotOverviewProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) _snack(context, _err(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final manage = canManageFarm(ref.watch(currentFarmProvider).role);
    final async = ref.watch(iotOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thiết bị')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(what: 'danh sách thiết bị', error: e, onRetry: () => ref.refresh(iotOverviewProvider.future)),
        data: (c) {
          final ov = c?.value;
          final d = ov?.devices.where((x) => x.id == widget.deviceId).firstOrNull;
          if (ov == null || d == null) return const Center(child: Text('Không tìm thấy thiết bị'));
          if (!_loaded) {
            _loaded = true;
            _name.text = d.name;
            _orchardId = d.orchardId;
            _blockId = d.blockId;
          }
          final sensors = ov.sensors.where((s) => s.deviceId == d.id).toList();
          return ScrollWithActionBar(
            action: manage ? FilledButton(onPressed: _busy ? null : _save, child: const Text('Lưu')) : null,
            child: ListView(padding: pagePadding(context), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(d.serial, style: const TextStyle(fontWeight: FontWeight.w700))),
                    OnlineDot(online: d.online),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    [
                      'Cập nhật ${timeAgo(d.lastSeenAt)}',
                      if (d.firmware != null) 'Firmware ${d.firmware}',
                      'Chu kỳ đo ${(d.sampleSec / 60).round()} phút',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  if (d.isController) ...[
                    const SizedBox(height: 8),
                    Text(
                      d.estop == true
                          ? 'Tủ điện: đang nhấn dừng khẩn cấp'
                          : 'Công tắc tủ điện: ${d.panelMode == null ? 'chưa rõ' : d.panelMode == 'AUTO' ? 'Tự động' : d.panelMode == 'MANUAL' ? 'Tay' : 'Tắt'}',
                    ),
                    Text(
                      [
                        for (final o in d.outputs)
                          '${o.isPump ? 'Bơm' : 'Van'} ${o.channel}: ${o.on == null ? 'chưa rõ' : o.on! ? 'bật' : 'tắt'}',
                      ].join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ]),
              ),
            ),
            if (manage) ...[
              const SizedBox(height: 8),
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Tên thiết bị')),
              const SizedBox(height: 12),
              LocationPicker(
                orchardId: _orchardId,
                blockId: _blockId,
                onChanged: (o, b) => setState(() {
                  _orchardId = o;
                  _blockId = b;
                }),
              ),
            ] else
              ListTile(title: const Text('Vị trí'), subtitle: Text(d.location.isEmpty ? 'Chưa gán vườn' : d.location)),
            const SizedBox(height: 16),
            const Text('Cảm biến', style: TextStyle(fontWeight: FontWeight.w700)),
            Card(
              child: Column(children: [
                if (sensors.isEmpty)
                  const ListTile(title: Text('Thiết bị chưa báo cảm biến nào. Kiểm tra kết nối của thiết bị.')),
                for (final s in sensors)
                  SensorTile(
                    sensor: s,
                    onTap: () => context.push(manage ? '/iot/sensors/${s.id}/settings' : '/iot/sensors/${s.id}'),
                  ),
              ]),
            ),
            if (manage) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: () => _remove(d),
                icon: const Icon(Icons.link_off),
                label: const Text('Gỡ khỏi trang trại'),
              ),
            ],
          ]));
        },
      ),
    );
  }
}
