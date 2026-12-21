import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../domain/orchard.dart';

/// Chọn một vườn bằng hàng chip trượt ngang, cùng kiểu với Ghi hoạt động: chạm một lần
/// thay vì mở ô thả xuống. [noneLabel] thêm lựa chọn "không gắn vườn" (giá trị null).
class OrchardChipPicker extends StatelessWidget {
  const OrchardChipPicker({
    super.key,
    required this.orchards,
    required this.selectedId,
    required this.onChanged,
    this.label = 'Vườn',
    this.noneLabel,
    this.noneFirst = true,
    this.errorText,
  });

  final List<Orchard> orchards;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final String label;
  final String? noneLabel;
  /// Đặt lựa chọn [noneLabel] lên đầu hàng (mặc định, như "Chung cả trang trại" ở Thu chi). Hàng chip tự cuộn
  /// tới chip đang chọn, nên để cuối hàng thì khi mặc định "Không gắn vườn" các vườn bị cuộn khuất bên trái.
  final bool noneFirst;
  final String? errorText;

  Widget _none() => ChoiceChip(
        label: Text(noneLabel!),
        selected: selectedId == null,
        onSelected: (_) => onChanged(null),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        ChipScrollRow(
          children: [
            if (noneLabel != null && noneFirst) _none(),
            for (final o in orchards)
              ChoiceChip(
                label: Text(o.name),
                selected: selectedId == o.id,
                onSelected: (_) => onChanged(o.id),
              ),
            if (noneLabel != null && !noneFirst) _none(),
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(errorText!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ),
      ],
    );
  }
}
