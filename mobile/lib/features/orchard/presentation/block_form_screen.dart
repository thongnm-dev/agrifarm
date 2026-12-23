import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/util/formatters.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/orchard.dart';
import 'orchard_providers.dart';
import 'tree_fields.dart';
import '../../../core/widgets/page_width.dart';

/// Sửa một khu vực của vườn cũ đang chia từ hai khu trở lên. Vườn thường nhập số cây ngay ở form vườn.
class BlockFormScreen extends ConsumerStatefulWidget {
  const BlockFormScreen({super.key, required this.orchardId, required this.blockId});
  final String orchardId;
  final String blockId;

  @override
  ConsumerState<BlockFormScreen> createState() => _BlockFormScreenState();
}

class _BlockFormScreenState extends ConsumerState<BlockFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _trees = TreeFieldsController();
  OrchardBlock? _block;
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _trees.dispose();
    super.dispose();
  }

  void _fill(OrchardBlock b) {
    _block = b;
    _name.text = b.name;
    _area.text = formatDecimalInput(b.areaHa);
    _trees.fill(b);
  }

  Future<void> _save() async {
    if (!validateAndReveal(_form)) return;
    final farm = ref.read(currentFarmProvider);
    final repo = ref.read(orchardRepositoryProvider);
    // Giữ nguyên chuỗi diện tích của server khi người dùng không sửa ("1.0000" và "1" là một).
    var area = parseDecimalInput(_area.text);
    if (_block?.areaHa != null && area != null && num.parse(area) == num.tryParse(_block!.areaHa!)) area = _block!.areaHa;
    final trees = _trees.value;
    final d = BlockDraft(
      name: _name.text.trim(),
      varietyName: trees.varietyName,
      areaHa: area,
      plantedYear: trees.plantedYear,
      treeCount: trees.treeCount,
      bearingCount: trees.bearingCount,
    );
    setState(() => _saving = true);
    await repo.updateBlock(farm.id, _block!, d, treeCountReason: _trees.reason);
    if (!mounted) return;
    showSnack(context, 'Đã lưu thay đổi', success: true);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    const title = Text('Sửa khu vực');
    final blocks = ref.watch(blocksProvider(widget.orchardId));
    if (_block == null) {
      final b = blocks.value?.where((b) => b.id == widget.blockId).firstOrNull;
      if (b == null) {
        return Scaffold(
          appBar: AppBar(title: title),
          body: Center(child: blocks.hasValue ? const Text('Không tìm thấy khu vực') : const CircularProgressIndicator()),
        );
      }
      _fill(b);
    }
    return DiscardGuard(
      dirty: _dirty && !_saving,
      child: Scaffold(
        appBar: AppBar(title: title),
        body: Form(
          key: _form,
          onChanged: () => setState(() => _dirty = true),
          // Không dùng ListView: ô cuộn khuất bị gỡ khỏi cây nên Form bỏ qua, lưu được cả giá trị sai.
        child: SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
            TreeFields(
              controller: _trees,
              usedVarieties: [for (final b in blocks.value ?? const <OrchardBlock>[]) ?b.varietyName],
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
