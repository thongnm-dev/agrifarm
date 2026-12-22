import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';
import '../../../core/widgets/page_width.dart';

/// WF-20 Thêm khu vực: tên, diện tích, năm trồng, số cây.
class BlockFormScreen extends ConsumerStatefulWidget {
  const BlockFormScreen({super.key, required this.orchardId});
  final String orchardId;

  @override
  ConsumerState<BlockFormScreen> createState() => _BlockFormScreenState();
}

class _BlockFormScreenState extends ConsumerState<BlockFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _year = TextEditingController();
  final _trees = TextEditingController();
  final _bearing = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _area, _year, _trees, _bearing]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final farm = ref.read(currentFarmProvider);
    await ref.read(orchardRepositoryProvider).createBlock(
          farm.id,
          widget.orchardId,
          BlockDraft(
            name: _name.text.trim(),
            areaHa: parseDecimalInput(_area.text),
            plantedYear: _int(_year),
            treeCount: _int(_trees),
            bearingCount: _int(_bearing),
          ),
        );
    if (mounted) context.pop();
  }

  String? _intValidator(String? v, {int? max}) {
    if (v == null || v.trim().isEmpty) return null;
    final n = int.tryParse(v.trim());
    if (n == null || n < 0) return 'Số không hợp lệ';
    if (max != null && n > max) return 'Không được lớn hơn $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm khu vực')),
      body: Form(
        key: _form,
        child: ListView(padding: pagePadding(context), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Tên khu vực *', hintText: 'Khu 1'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên khu vực' : null,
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
          TextFormField(
            controller: _year,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Năm trồng'),
            validator: (v) {
              final err = _intValidator(v, max: thisYear);
              if (err != null) return err;
              final n = _int(_year);
              return (n != null && n < 1950) ? 'Năm trồng không hợp lệ' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _trees,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Tổng số cây', suffixText: 'cây'),
            validator: (v) => _intValidator(v),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _bearing,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Số cây đang cho trái',
                suffixText: 'cây',
                helperText: 'Dùng để tính năng suất trung bình (kg/cây)'),
            validator: (v) {
              final err = _intValidator(v, max: _int(_trees));
              if (err != null) return err;
              if (_int(_bearing) != null && _int(_trees) == null) {
                return 'Nhập tổng số cây trước';
              }
              return null;
            },
          ),
        ]),
      ),
      bottomNavigationBar: FormActionBar(
        children: [FilledButton(onPressed: _save, child: const Text('Lưu'))],
      ),
    );
  }
}
