import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';
import '../../../core/widgets/page_width.dart';

/// WF-04 Thêm/Sửa vườn. Lưu ngay trên máy, đồng bộ sau.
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
  DateTime? _plantedOn;
  Orchard? _editing;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.orchardId != null) {
      final o = ref.read(orchardProvider(widget.orchardId!)).value;
      if (o != null) _fill(o);
    }
  }

  void _fill(Orchard o) {
    _editing = o;
    _name.text = o.name;
    _code.text = o.code ?? '';
    _areaCode.text = o.plantingAreaCode ?? '';
    _area.text = formatDecimalInput(o.areaHa);
    _address.text = o.address ?? '';
    _notes.text = o.notes ?? '';
    // Tọa độ giữ dấu chấm (dấu phẩy ngăn vĩ độ/kinh độ), chỉ bỏ số 0 thừa: "12.700000" → "12.7".
    String coord(Object? v) => num.tryParse('$v')?.toString() ?? '$v';
    _location.text = o.hasLocation ? '${coord(o.latitude)}, ${coord(o.longitude)}' : '';
    _plantedOn = o.plantedOn == null ? null : DateTime.tryParse(o.plantedOn!);
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _areaCode, _area, _address, _notes, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final loc = parseLatLon(_location.text);
    final draft = OrchardDraft(
      name: _name.text.trim(),
      code: _opt(_code),
      plantingAreaCode: _opt(_areaCode),
      areaHa: parseDecimalInput(_area.text),
      plantedOn: _plantedOn == null ? null : DateFormat('yyyy-MM-dd').format(_plantedOn!),
      address: _opt(_address),
      latitude: loc?.lat,
      longitude: loc?.lon,
      notes: _opt(_notes),
    );
    final repo = ref.read(orchardRepositoryProvider);
    if (_editing != null) {
      await repo.updateOrchard(_editing!, draft);
      if (mounted) context.pop();
      return;
    }
    final farm = ref.read(currentFarmProvider);
    final id = await repo.createOrchard(farm.id, draft);
    if (mounted) context.pushReplacement('/orchards/$id');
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _plantedOn ?? DateTime(now.year - 5),
      firstDate: DateTime(1970),
      lastDate: now,
      locale: const Locale('vi'),
    );
    if (d != null) setState(() => _plantedOn = d);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.orchardId != null && _editing == null) {
      final o = ref.watch(orchardProvider(widget.orchardId!)).value;
      if (o == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Sửa vườn')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      _fill(o);
    }
    return DiscardGuard(
      dirty: widget.orchardId == null && _name.text.trim().isNotEmpty,
      child: Scaffold(
      appBar: AppBar(title: Text(widget.orchardId == null ? 'Thêm vườn' : 'Sửa vườn')),
      body: Form(
        key: _form,
        child: ListView(padding: pagePadding(context), children: [
          TextFormField(
            controller: _name,
            onChanged: (_) => setState(() {}),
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
          InkWell(
            onTap: _pickDate,
            // Chưa chọn: nhãn nằm trong ô như các ô trống khác, không hiện chữ "Chọn ngày" trông như đã có giá trị.
            child: InputDecorator(
              isEmpty: _plantedOn == null,
              decoration: const InputDecoration(labelText: 'Ngày trồng', suffixIcon: Icon(Icons.calendar_today)),
              child: Text(_plantedOn == null ? '' : DateFormat('dd/MM/yyyy').format(_plantedOn!)),
            ),
          ),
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
          const SizedBox(height: 8),
          if (_editing == null) const Text('Giống và số cây nhập theo khu vực ở bước tiếp theo.'),
        ]),
      ),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: _save, child: const Text('Lưu'))],
      ),
      ),
    );
  }
}
