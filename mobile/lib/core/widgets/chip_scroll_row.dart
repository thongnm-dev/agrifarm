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
  bool _moreLeft = false;
  bool _moreRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void didUpdateWidget(ChipScrollRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
                  widget.children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
