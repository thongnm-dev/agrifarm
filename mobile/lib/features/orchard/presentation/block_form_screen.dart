import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';
import '../../../core/widgets/page_width.dart';

/// Giống phổ biến để chọn bằng một chạm; giống khác thì gõ tên.
const _commonVarieties = ['Ri6', 'Dona', 'Musang King'];
const _countReasons = ['Cây chết', 'Trồng dặm', 'Bắt đầu cho trái', 'Đếm lại'];

/// WF-20 Thêm, sửa khu vực: tên, giống, diện tích, năm trồng, số cây.
class BlockFormScreen extends ConsumerStatefulWidget {
  const BlockFormScreen({super.key, required this.orchardId, this.blockId});
  final String orchardId;

  /// null = thêm khu vực mới.
  final String? blockId;

  @override
  ConsumerState<BlockFormScreen> createState() => _BlockFormScreenState();
}

class _BlockFormScreenState extends ConsumerState<BlockFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _variety = TextEditingController();
  final _area = TextEditingController();
  final _year = TextEditingController();
  final _trees = TextEditingController();
  final _bearing = TextEditingController();
  OrchardBlock? _block;
  String? _reason;
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _variety, _area, _year, _trees, _bearing]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(OrchardBlock b) {
    _block = b;
    _name.text = b.name;
    _variety.text = b.varietyName ?? '';
    _area.text = formatDecimalInput(b.areaHa);
    _year.text = b.plantedYear?.toString() ?? '';
    _trees.text = b.treeCount > 0 ? '${b.treeCount}' : '';
    _bearing.text = b.bearingCount > 0 ? '${b.bearingCount}' : '';
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  bool get _countsChanged =>
      _block != null && ((_int(_trees) ?? 0) != _block!.treeCount || (_int(_bearing) ?? 0) != _block!.bearingCount);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final farm = ref.read(currentFarmProvider);
    final repo = ref.read(orchardRepositoryProvider);
    // Giữ nguyên chuỗi diện tích của server khi người dùng không sửa ("1.0000" và "1" là một).
    var area = parseDecimalInput(_area.text);
    if (_block?.areaHa != null && area != null && num.parse(area) == num.tryParse(_block!.areaHa!)) area = _block!.areaHa;
    final d = BlockDraft(
      name: _name.text.trim(),
      varietyName: _variety.text.trim().isEmpty ? null : _variety.text.trim(),
      areaHa: area,
      plantedYear: _int(_year),
      treeCount: _int(_trees),
      bearingCount: _int(_bearing),
    );
    setState(() => _saving = true);
    if (_block == null) {
      await repo.createBlock(farm.id, widget.orchardId, d);
    } else {
      await repo.updateBlock(farm.id, _block!, d, treeCountReason: _reason);
    }
    if (!mounted) return;
    if (_block != null) showSnack(context, 'Đã lưu thay đổi', success: true);
    context.pop();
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
    final editing = widget.blockId != null;
    final title = Text(editing ? 'Sửa khu vực' : 'Thêm khu vực');
    final blocks = ref.watch(blocksProvider(widget.orchardId));
    if (editing && _block == null) {
      final b = blocks.value?.where((b) => b.id == widget.blockId).firstOrNull;
      if (b == null) {
        return Scaffold(
          appBar: AppBar(title: title),
          body: Center(child: blocks.hasValue ? const Text('Không tìm thấy khu vực') : const CircularProgressIndicator()),
        );
      }
      _fill(b);
    }
    // Giống đã dùng trong vườn đứng trước, rồi tới các giống phổ biến.
    final varieties = <String>{
      for (final b in blocks.value ?? const <OrchardBlock>[]) ?b.varietyName,
      ..._commonVarieties,
    }.take(6);
    final thisYear = DateTime.now().year;
    return DiscardGuard(
      dirty: _dirty && !_saving,
      child: Scaffold(
        appBar: AppBar(title: title),
        body: Form(
          key: _form,
          onChanged: () => setState(() => _dirty = true),
          child: ListView(padding: pagePadding(context), children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tên khu vực *', hintText: 'Khu 1'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên khu vực' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _variety,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Giống', hintText: 'Chọn bên dưới hoặc gõ tên giống'),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final v in varieties)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(v),
                  selected: _variety.text.trim().toLowerCase() == v.toLowerCase(),
                  onSelected: (on) => _variety.text = on ? v : '',
                ),
            ]),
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
            if (_countsChanged) ...[
              const SizedBox(height: 16),
              const Text('Vì sao số cây thay đổi?', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final r in _countReasons)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(r),
                    selected: _reason == r,
                    onSelected: (on) => setState(() => _reason = on ? r : null),
                  ),
              ]),
            ],
          ]),
        ),
        bottomNavigationBar: FormActionBar(
          children: [FilledButton(onPressed: _saving ? null : _save, child: const Text('Lưu'))],
        ),
      ),
    );
  }
}
