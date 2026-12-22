import 'package:material_ui/material_ui.dart';

/// Hàng chip (lọc, lựa chọn, lối tắt) luôn nằm trên một dòng; nhiều chip thì trượt ngang để xem thêm.
/// Mép phải mờ dần khi còn chip phía sau, mép trái mờ khi đã trượt qua, để người dùng biết còn lựa chọn.
class ChipScrollRow extends StatefulWidget {
  const ChipScrollRow({super.key, required this.children, this.spacing = 8, this.padding = EdgeInsets.zero});

  final List<Widget> children;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  State<ChipScrollRow> createState() => _ChipScrollRowState();
}

class _ChipScrollRowState extends State<ChipScrollRow> {
  final _controller = ScrollController();
  final _keys = <GlobalKey>[];
  bool _moreLeft = false;
  bool _moreRight = false;
  int? _shownSelected;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _update();
      _revealSelected();
    });
  }

  @override
  void didUpdateWidget(ChipScrollRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _update();
      _revealSelected();
    });
  }

  /// Chip đang chọn đầu tiên (ChoiceChip/FilterChip có selected = true), nếu có.
  int? _selectedIndex() {
    for (var i = 0; i < widget.children.length; i++) {
      final w = widget.children[i];
      if ((w is ChoiceChip && w.selected) || (w is FilterChip && w.selected)) return i;
    }
    return null;
  }

  /// Khi mở form sửa, chip đã chọn có thể nằm ngoài màn hình (ví dụ vườn thứ 4): cuộn tới để
  /// người dùng thấy đang chọn gì. Chỉ cuộn khi lựa chọn đổi, và chỉ khi chip chưa hiện đủ.
  void _revealSelected() {
    if (!mounted) return;
    final i = _selectedIndex();
    if (i == _shownSelected) return;
    _shownSelected = i;
    if (i == null || i >= _keys.length) return;
    final ctx = _keys[i].currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject();
    if (box == null || !_controller.hasClients) return;
    // Chỉ cuộn hàng chip. `Scrollable.ensureVisible` cuộn cả danh sách dọc bên ngoài, làm màn nhảy
    // xuống khi mở báo cáo hoặc form.
    final p = _controller.position;
    p.ensureVisible(box, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    p.ensureVisible(box, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  GlobalKey _keyAt(int i) {
    while (_keys.length <= i) {
      _keys.add(GlobalKey());
    }
    return _keys[i];
  }

  void _update() {
    if (!mounted || !_controller.hasClients) return;
    final p = _controller.position;
    final left = p.pixels > 1;
    final right = p.pixels < p.maxScrollExtent - 1;
    if (left != _moreLeft || right != _moreRight) {
      setState(() {
        _moreLeft = left;
        _moreRight = right;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Luôn bọc ShaderMask (kể cả khi không mờ mép) để cây widget không đổi khi trượt, tránh mất vị trí cuộn.
    // Căn trái cả khi ít chip (Column cha có thể căn giữa).
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _update();
          return false;
        },
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            colors: [
              _moreLeft ? Colors.transparent : Colors.black,
              Colors.black,
              Colors.black,
              _moreRight ? Colors.transparent : Colors.black,
            ],
            stops: const [0, 0.08, 0.88, 1],
          ).createShader(rect),
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: widget.padding,
            child: Row(
              children: [
                for (var i = 0; i < widget.children.length; i++) ...[
                  if (i > 0) SizedBox(width: widget.spacing),
                  KeyedSubtree(key: _keyAt(i), child: widget.children[i]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
