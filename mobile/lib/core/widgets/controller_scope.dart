import 'package:material_ui/material_ui.dart';

/// Giữ các ô nhập của một hộp thoại hoặc bảng trượt sống đúng bằng chính nó.
///
/// `showDialog` trả kết quả ngay khi bấm nút, trong khi hộp thoại còn chạy hiệu ứng đóng. Gọi
/// `controller.dispose()` ngay sau `await showDialog` làm ô nhập dựng lại với controller đã hủy
/// (màn đỏ ở bản debug); không gọi thì rò bộ nhớ. Bọc nội dung bằng widget này để controller được
/// hủy khi hộp thoại rời hẳn cây widget. Đọc `controller.text` sau `await` vẫn an toàn.
class ControllerScope extends StatefulWidget {
  const ControllerScope({super.key, required this.controllers, required this.child});

  final List<ChangeNotifier> controllers;
  final Widget child;

  @override
  State<ControllerScope> createState() => _ControllerScopeState();
}

class _ControllerScopeState extends State<ControllerScope> {
  late final List<ChangeNotifier> _owned = widget.controllers;

  @override
  void initState() {
    super.initState();
    _owned; // Chốt danh sách ngay từ đầu, builder dựng lại không đổi được.
  }

  @override
  void dispose() {
    for (final c in _owned) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
