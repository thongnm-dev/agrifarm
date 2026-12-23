import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';
import 'tree_fields.dart';
import '../../../core/widgets/page_width.dart';

/// WF-04 Thêm/Sửa vườn, gồm cả giống, năm trồng và số cây. Lưu ngay trên máy, đồng bộ sau.
class OrchardFormScreen extends ConsumerStatefulWidget {
  const OrchardFormScreen({super.key, this.orchardId});

  /// null = thêm vườn mới.
  final String? orchardId;

  @override
  ConsumerState<OrchardFormScreen> createState() => _OrchardFormScreenState();
}

class _OrchardFormScreenState extends ConsumerState<OrchardFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _areaCode = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  final _location = TextEditingController();
  final _trees = TreeFieldsController();
  Orchard? _editing;
  List<OrchardBlock> _blocks = const [];
  int? _shownYear;
  bool _locating = false;
  bool _dirty = false;
  bool _saving = false;

  void _fill(Orchard o, List<OrchardBlock> blocks) {
    _editing = o;
    _blocks = blocks;
    _name.text = o.name;
    _code.text = o.code ?? '';
    _areaCode.text = o.plantingAreaCode ?? '';
    _area.text = formatDecimalInput(o.areaHa ?? (blocks.length == 1 ? blocks.single.areaHa : null));
    _address.text = o.address ?? '';
    _notes.text = o.notes ?? '';
    // Tọa độ giữ dấu chấm (dấu phẩy ngăn vĩ độ/kinh độ), chỉ bỏ số 0 thừa: "12.700000" → "12.7".
    String coord(Object? v) => num.tryParse('$v')?.toString() ?? '$v';
    _location.text = o.hasLocation ? '${coord(o.latitude)}, ${coord(o.longitude)}' : '';
    if (blocks.length < 2) _trees.fill(blocks.firstOrNull, plantedYear: _yearOf(o.plantedOn));
    _shownYear = _trees.value.plantedYear;
  }

  static int? _yearOf(String? date) => date == null ? null : DateTime.tryParse(date)?.year;

  @override
  void dispose() {
    _trees.dispose();
    for (final c in [_name, _code, _areaCode, _area, _address, _notes, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!validateAndReveal(_form)) return;
    final loc = parseLatLon(_location.text);
    final split = _blocks.length > 1;
    final trees = split ? null : _trees.value;
    // Ngày trồng đã ghi trước đây được giữ, trừ khi người dùng đổi sang năm khác.
    final oldDate = _editing?.plantedOn;
    final plantedOn = split || trees?.plantedYear == _shownYear ? oldDate : null;
    final draft = OrchardDraft(
      name: _name.text.trim(),
      code: _opt(_code),
      plantingAreaCode: _opt(_areaCode),
      areaHa: parseDecimalInput(_area.text),
      plantedOn: plantedOn,
      address: _opt(_address),
      latitude: loc?.lat,
      longitude: loc?.lon,
      notes: _opt(_notes),
    );
    final repo = ref.read(orchardRepositoryProvider);
    final farm = ref.read(currentFarmProvider);
    setState(() => _saving = true);
    final id = await repo.saveOrchard(farm.id, draft, current: _editing, trees: trees, treeCountReason: _trees.reason);
    if (!mounted) return;
    if (_editing != null) {
      showSnack(context, 'Đã lưu thay đổi', success: true);
      context.pop();
    } else {
      context.pushReplacement('/orchards/$id');
    }
  }

  /// Lấy tọa độ hiện tại của điện thoại. Người dùng nên đứng trong vườn khi bấm.
  Future<void> _useCurrentLocation() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        messenger.showSnackBar(const SnackBar(content: Text('Hãy bật định vị (GPS) trên điện thoại')));
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Chưa được phép dùng vị trí. Bạn có thể dán tọa độ từ Google Maps')));
        return;
      }
      final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      _location.text = '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Không lấy được vị trí, vui lòng thử lại')));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.orchardId != null && _editing == null) {
      // Chờ cả vườn lẫn số cây rồi mới điền, không thì ô số cây trống dù vườn đã có số.
      final orchard = ref.watch(orchardProvider(widget.orchardId!));
      final blocks = ref.watch(blocksProvider(widget.orchardId!));
      final o = orchard.value;
      final bs = blocks.value;
      if (o == null || bs == null || (bs.isEmpty && o.blockCount > 0)) {
        final error = orchard.error ?? blocks.error;
        return Scaffold(
          appBar: AppBar(title: const Text('Sửa vườn')),
          body: error != null
              ? LoadError(
                  what: 'thông tin vườn',
                  error: error,
                  onRetry: () {
                    ref.invalidate(orchardProvider(widget.orchardId!));
                    return ref.refresh(blocksProvider(widget.orchardId!).future);
                  },
                )
              : const Center(child: CircularProgressIndicator()),
        );
      }
      _fill(o, bs);
    }
    return DiscardGuard(
      dirty: _dirty && !_saving,
      child: Scaffold(
      appBar: AppBar(title: Text(widget.orchardId == null ? 'Thêm vườn' : 'Sửa vườn')),
      body: Form(
        key: _form,
        onChanged: () => setState(() => _dirty = true),
        // Không dùng ListView: ô cuộn khuất bị gỡ khỏi cây nên Form bỏ qua, lưu được cả giá trị sai.
        child: SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Tên vườn *'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên vườn' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Diện tích (ha)', suffixText: 'ha'),
            validator: (v) =>
                (v != null && v.trim().isNotEmpty && parseDecimalInput(v) == null)
                    ? 'Diện tích không hợp lệ'
                    : null,
          ),
          const SizedBox(height: 12),
          if (_blocks.length > 1)
            _SplitTrees(orchardId: widget.orchardId!)
          else
            TreeFields(controller: _trees, usedVarieties: [for (final b in _blocks) ?b.varietyName]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            decoration: const InputDecoration(labelText: 'Địa chỉ'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('orchard-location'),
            controller: _location,
            keyboardType: TextInputType.text,
            decoration: const InputDecoration(
              labelText: 'Vị trí GPS (vĩ độ, kinh độ)',
              hintText: 'Ví dụ: 12.681234, 108.041111',
              helperText: 'Dùng để xem dự báo thời tiết đúng nơi vườn. Có thể dán từ Google Maps',
              helperMaxLines: 2,
            ),
            validator: (v) =>
                (v != null && v.trim().isNotEmpty && parseLatLon(v) == null) ? 'Tọa độ không hợp lệ' : null,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _locating ? null : _useCurrentLocation,
              icon: _locating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: const Text('Dùng vị trí hiện tại'),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _code,
            decoration: const InputDecoration(labelText: 'Mã vườn (không bắt buộc)'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _areaCode,
            decoration: const InputDecoration(
                labelText: 'Mã số vùng trồng',
                helperText: 'Không bắt buộc, dùng cho truy xuất nguồn gốc'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
        ]),
        ),
      ),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu'))],
      ),
      ),
    );
  }
}

/// Vườn cũ đã ghi số cây theo nhiều phần: số cây sửa ở từng phần, để không mất số riêng của mỗi phần.
class _SplitTrees extends ConsumerWidget {
  const _SplitTrees({required this.orchardId});
  final String orchardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = ref.watch(blocksProvider(orchardId)).value ?? const <OrchardBlock>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Vườn này đang ghi số cây theo ${blocks.length} khu. Bấm vào khu để sửa giống và số cây.',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      for (final b in blocks)
        AppTile(
          title: Text(b.name),
          subtitle: Text([?b.varietyName, '${formatNumber(b.treeCount)} cây'].join(' · ')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/orchards/$orchardId/blocks/${b.id}'),
        ),
    ]);
  }
}
