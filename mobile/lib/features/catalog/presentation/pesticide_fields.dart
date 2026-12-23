import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ba ô riêng của thuốc bảo vệ thực vật, dùng chung cho hộp thêm nhanh và màn sửa sản phẩm.
class PesticideFields extends StatelessWidget {
  const PesticideFields({
    super.key,
    required this.formulation,
    required this.ingredient,
    required this.phi,
    this.onFormulationChanged,
  });

  final TextEditingController formulation;
  final TextEditingController ingredient;
  final TextEditingController phi;
  final VoidCallback? onFormulationChanged;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    TextFormField(
      controller: formulation,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(labelText: 'Dạng thuốc', hintText: 'EC, SC, WG, WP...'),
      onChanged: (_) => onFormulationChanged?.call(),
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: ingredient,
      decoration: const InputDecoration(labelText: 'Hoạt chất'),
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: phi,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
      decoration: const InputDecoration(labelText: 'Thời gian cách ly', suffixText: 'ngày'),
    ),
  ]);
}
