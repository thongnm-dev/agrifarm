import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/orchard.dart';
import 'orchard_providers.dart';

/// Bộ lọc vườn ở đầu màn hình xem số liệu (Thu chi, Báo cáo, Trợ lý): một kiểu ô thả xuống, null = tất cả vườn.
/// Trong form ghi chép thì dùng OrchardChipPicker.
class OrchardFilterField extends ConsumerWidget {
  const OrchardFilterField({super.key, required this.orchards, required this.value, required this.onChanged});

  final List<Orchard> orchards;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DropdownButtonFormField<String?>(
    key: ValueKey('orchard-filter-$value'),
    isExpanded: true,
    initialValue: value,
    decoration: const InputDecoration(isDense: true, labelText: 'Vườn', prefixIcon: Icon(Icons.park_outlined)),
    items: [
      const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
      for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
      // Đang xem dữ liệu của vườn đã lưu trữ: vườn không có trong danh sách nhưng ô lọc vẫn phải ghi đúng tên.
      if (value != null && orchards.every((o) => o.id != value))
        DropdownMenuItem(value: value, child: Text(ref.watch(orchardProvider(value!)).value?.name ?? 'Vườn đã lưu trữ')),
    ],
    onChanged: onChanged,
  );
}
