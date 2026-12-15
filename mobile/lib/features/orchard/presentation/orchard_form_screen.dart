import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';

/// WF-04 Thêm vườn. Lưu ngay trên máy, đồng bộ sau.
class OrchardFormScreen extends ConsumerStatefulWidget {
  const OrchardFormScreen({super.key});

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
  DateTime? _plantedOn;

  @override
  void dispose() {
    for (final c in [_name, _code, _areaCode, _area, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final farm = ref.read(currentFarmProvider);
    final id = await ref.read(orchardRepositoryProvider).createOrchard(
          farm.id,
          OrchardDraft(
            name: _name.text.trim(),
            code: _opt(_code),
            plantingAreaCode: _opt(_areaCode),
            areaHa: parseDecimalInput(_area.text),
            plantedOn: _plantedOn == null
                ? null
                : DateFormat('yyyy-MM-dd').format(_plantedOn!),
            address: _opt(_address),
            notes: _opt(_notes),
          ),
        );
    if (mounted) context.pushReplacement('/orchards/$id');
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
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm vườn')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Tên vườn *'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên vườn' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _code,
            decoration: const InputDecoration(labelText: 'Mã vườn'),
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
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Diện tích', suffixText: 'ha'),
            validator: (v) =>
                (v != null && v.trim().isNotEmpty && parseDecimalInput(v) == null)
                    ? 'Diện tích không hợp lệ'
                    : null,
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày trồng'),
              child: Text(_plantedOn == null
                  ? 'Chọn ngày'
                  : DateFormat('dd/MM/yyyy').format(_plantedOn!)),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            decoration: const InputDecoration(labelText: 'Địa chỉ'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
          const SizedBox(height: 8),
          const Text('Giống và số cây nhập theo khu vực ở bước tiếp theo.'),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('LƯU')),
        ]),
      ),
    );
  }
}
