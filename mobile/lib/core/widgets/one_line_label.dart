import 'package:material_ui/material_ui.dart';

/// Nhãn ngắn luôn nằm trên một dòng: nếu thiếu chỗ thì thu nhỏ chữ cho vừa
/// thay vì xuống dòng. Dùng cho nhãn của ButtonSegment, vì SegmentedButton không
/// nhận `foregroundBuilder` từ theme như các nút thường (xem oneLineButtonLabel).
class OneLineLabel extends StatelessWidget {
  const OneLineLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}
