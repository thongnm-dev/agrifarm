import 'package:material_ui/material_ui.dart';

import '../domain/orchard.dart';

/// Giống phổ biến để chọn bằng một chạm; giống khác thì gõ tên.
const _commonVarieties = ['Ri6', 'Dona', 'Musang King'];

/// Trạng thái của nhóm ô [TreeFields].
class TreeFieldsController {
  final variety = TextEditingController();
  final year = TextEditingController();
  final trees = TextEditingController();
  final bearing = TextEditingController();

  /// [block] là bản đang lưu; [plantedYear] dùng khi bản đó chưa có năm trồng.
  void fill(OrchardBlock? block, {int? plantedYear}) {
    variety.text = block?.varietyName ?? '';
    year.text = (block?.plantedYear ?? plantedYear)?.toString() ?? '';
    trees.text = (block?.treeCount ?? 0) > 0 ? '${block!.treeCount}' : '';
    bearing.text = (block?.bearingCount ?? 0) > 0 ? '${block!.bearingCount}' : '';
  }

  static int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  TreeInfo get value => TreeInfo(
    varietyName: variety.text.trim().isEmpty ? null : variety.text.trim(),
    plantedYear: _int(year),
    treeCount: _int(trees),
    bearingCount: _int(bearing),
  );

  void dispose() {
    for (final c in [variety, year, trees, bearing]) {
      c.dispose();
    }
  }
}

/// Giống, năm trồng, tổng số cây, số cây cho trái. Đặt trong một [Form] có onChanged gọi setState
/// để chip giống cập nhật theo ô nhập.
class TreeFields extends StatelessWidget {
  const TreeFields({super.key, required this.controller, this.usedVarieties = const []});
  final TreeFieldsController controller;

  /// Giống đã dùng trong vườn, đứng trước các giống phổ biến.
  final Iterable<String> usedVarieties;

  String? _intValidator(String? v, {int? max}) {
    if (v == null || v.trim().isEmpty) return null;
    final n = int.tryParse(v.trim());
    if (n == null || n < 0) return 'Số không hợp lệ';
    if (max != null && n > max) return 'Không được lớn hơn $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final varieties = <String>{...usedVarieties, ..._commonVarieties}.take(6);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextFormField(
        key: const Key('tree-count'),
        controller: c.trees,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Tổng số cây', suffixText: 'cây'),
        validator: _intValidator,
      ),
      const SizedBox(height: 12),
      TextFormField(
        key: const Key('bearing-count'),
        controller: c.bearing,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Số cây đang cho trái',
          suffixText: 'cây',
          helperText: 'Dùng để tính năng suất trung bình (kg/cây)',
        ),
        validator: (v) {
          final trees = c.value.treeCount;
          final err = _intValidator(v, max: trees);
          if (err != null) return err;
          return (c.value.bearingCount ?? 0) > 0 && trees == null ? 'Nhập tổng số cây trước' : null;
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: c.variety,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Giống', hintText: 'Chọn bên dưới hoặc gõ tên giống'),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (final v in varieties)
          ChoiceChip(
            showCheckmark: false,
            label: Text(v),
            selected: c.variety.text.trim().toLowerCase() == v.toLowerCase(),
            onSelected: (on) => c.variety.text = on ? v : '',
          ),
      ]),
      const SizedBox(height: 12),
      TextFormField(
        key: const Key('planted-year'),
        controller: c.year,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Năm trồng', hintText: 'Ví dụ 2019'),
        validator: (v) {
          final err = _intValidator(v, max: DateTime.now().year);
          if (err != null) return err;
          final n = c.value.plantedYear;
          return (n != null && n < 1950) ? 'Năm trồng không hợp lệ' : null;
        },
      ),
    ]);
  }
}
