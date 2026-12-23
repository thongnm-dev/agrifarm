import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/chip_scroll_row.dart';
import '../domain/orchard.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/domain/finance.dart' show canConfirm;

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
        if (orchards.isEmpty && noneLabel == null)
          const NeedOrchardCard()
        else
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
            child: Text(errorText!, style: const TextStyle(color: AppColors.error, fontSize: AppText.caption)),
          ),
      ],
    );
  }
}

/// Thay cho hàng chip rỗng khi trang trại chưa có vườn: form nào cần vườn cũng phải chỉ ra bước tiếp theo.
class NeedOrchardCard extends ConsumerWidget {
  const NeedOrchardCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Chỉ quản lý trở lên thêm được vườn.
    final manage = canConfirm(ref.watch(currentFarmProvider).role);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Thêm vườn trước đã', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(manage ? 'Mỗi lần ghi đều gắn với một vườn.' : 'Nhờ chủ vườn thêm vườn, sau đó bạn ghi được.'),
        if (manage) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
            onPressed: () => context.push('/orchards/new'),
            icon: const Icon(Icons.add),
            label: const Text('Thêm vườn'),
          ),
        ],
      ]),
    );
  }
}
