import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

/// Nút "+ Ghi nhận" thu về chỉ còn dấu "+" khi cuộn xuống để không che số liệu, mở lại khi cuộn lên.
/// Màn thấp (dưới 700 điểm) luôn thu gọn: nút dài che mất một dòng nội dung ngay lúc mở màn.
/// [builder] nhận trạng thái mở rộng và dựng cả Scaffold.
class CollapsingFab extends StatefulWidget {
  const CollapsingFab({super.key, required this.builder});
  final Widget Function(BuildContext context, bool extended) builder;

  @override
  State<CollapsingFab> createState() => _CollapsingFabState();
}

class _CollapsingFabState extends State<CollapsingFab> {
  bool _extended = true;

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final extended = switch (n.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _extended,
    };
    if (extended != _extended) setState(() => _extended = extended);
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<UserScrollNotification>(
    onNotification: _onScroll,
    child: widget.builder(context, _extended && MediaQuery.sizeOf(context).height >= 700),
  );
}
