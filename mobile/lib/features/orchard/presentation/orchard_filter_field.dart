import 'package:material_ui/material_ui.dart';

import '../domain/orchard.dart';

/// Bộ lọc vườn ở đầu màn hình xem số liệu (Thu chi, Báo cáo, Trợ lý): một kiểu ô thả xuống, null = tất cả vườn.
/// Trong form ghi chép thì dùng OrchardChipPicker.
class OrchardFilterField extends StatelessWidget {
  const OrchardFilterField({super.key, required this.orchards, required this.value, required this.onChanged});

  final List<Orchard> orchards;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
    key: ValueKey('orchard-filter-$value'),
    isExpanded: true,
    initialValue: value,
    decoration: const InputDecoration(isDense: true, labelText: 'Vườn', prefixIcon: Icon(Icons.park_outlined)),
    items: [
      const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
      for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
    ],
    onChanged: onChanged,
  );
}
