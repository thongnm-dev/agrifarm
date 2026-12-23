import 'package:material_ui/material_ui.dart';

import '../domain/orchard.dart';

/// Giống phổ biến để chọn bằng một chạm; giống khác thì gõ tên.
const _commonVarieties = ['Ri6', 'Dona', 'Musang King'];
const _countReasons = ['Cây chết', 'Trồng dặm', 'Bắt đầu cho trái', 'Đếm lại'];

/// Trạng thái của nhóm ô [TreeFields].
class TreeFieldsController {
  final variety = TextEditingController();
  final year = TextEditingController();
  final trees = TextEditingController();
  final bearing = TextEditingController();
  OrchardBlock? _saved;
  String? reason;

  /// [block] là bản đang lưu; [plantedYear] dùng khi bản đó chưa có năm trồng.
  void fill(OrchardBlock? block, {int? plantedYear}) {
    _saved = block;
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

  /// Đã từng ghi số cây và giờ sửa số khác: hỏi lý do. Nhập lần đầu thì không hỏi.
  bool get countsChanged {
    final s = _saved;
    if (s == null || (s.treeCount == 0 && s.bearingCount == 0)) return false;
    return (_int(trees) ?? 0) != s.treeCount || (_int(bearing) ?? 0) != s.bearingCount;
  }

  void dispose() {
    for (final c in [variety, year, trees, bearing]) {
      c.dispose();
    }
  }
}

/// Giống, năm trồng, tổng số cây, số cây cho trái. Đặt trong một [Form] có onChanged gọi setState
/// để chip giống và câu hỏi lý do cập nhật theo ô nhập.
class TreeFields extends StatefulWidget {
  const TreeFields({super.key, required this.controller, this.usedVarieties = const []});
  final TreeFieldsController controller;

  /// Giống đã dùng trong vườn, đứng trước các giống phổ biến.
  final Iterable<String> usedVarieties;

  @override
  State<TreeFields> createState() => _TreeFieldsState();
}

class _TreeFieldsState extends State<TreeFields> {
  String? _intValidator(String? v, {int? max}) {
    if (v == null || v.trim().isEmpty) return null;
    final n = int.tryParse(v.trim());
    if (n == null || n < 0) return 'Số không hợp lệ';
    if (max != null && n > max) return 'Không được lớn hơn $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final varieties = <String>{...widget.usedVarieties, ..._commonVarieties}.take(6);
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
      if (c.countsChanged) ...[
        const SizedBox(height: 12),
        const Text('Vì sao số cây thay đổi?', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final r in _countReasons)
            ChoiceChip(
              showCheckmark: false,
              label: Text(r),
              selected: c.reason == r,
              onSelected: (on) => setState(() => c.reason = on ? r : null),
            ),
        ]),
      ],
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
