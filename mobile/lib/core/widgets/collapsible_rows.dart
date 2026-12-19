import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Danh sách dòng chỉ hiện [visible] dòng đầu, kèm nút "Xem thêm N" / "Thu gọn".
///
/// Dùng cho các khối lặp theo vườn trên Tổng quan: trang trại nhiều vườn không bị đẩy
/// phần bên dưới (biểu đồ, hoạt động gần đây) xuống quá xa.
class CollapsibleRows extends StatefulWidget {
  const CollapsibleRows({
    super.key,
    required this.children,
    this.visible = 3,
    this.moreLabel = 'vườn',
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final int visible;

  /// Danh từ sau số lượng: "Xem thêm 5 vườn".
  final String moreLabel;

  /// Lề của nút Xem thêm, để thẳng hàng với các dòng.
  final EdgeInsetsGeometry padding;

  @override
  State<CollapsibleRows> createState() => _CollapsibleRowsState();
}

class _CollapsibleRowsState extends State<CollapsibleRows> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final all = widget.children;
    // Chỉ ẩn khi ẩn được từ 2 dòng trở lên; ẩn 1 dòng thì nút "Xem thêm" chiếm chỗ bằng chính dòng đó.
    final collapsible = all.length > widget.visible + 1;
    final shown = collapsible && !_expanded ? all.take(widget.visible).toList() : all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ...shown,
        if (collapsible)
          Padding(
            padding: widget.padding,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.primary, minimumSize: const Size(0, 44)),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                label: Text(
                  _expanded ? 'Thu gọn' : 'Xem thêm ${all.length - widget.visible} ${widget.moreLabel}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}
