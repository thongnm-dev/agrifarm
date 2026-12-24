import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// ListTile dùng chung của ứng dụng.
///
/// Dòng bấm được (có [onTap] hoặc [onLongPress]) được vẽ thành một thẻ trắng nổi như mockup:
/// bo góc, đổ bóng mềm và hiệu ứng gợn khi chạm, để người dùng nhận ra ngay là bấm được. Dòng chỉ hiển thị (không bấm được) giữ nguyên
/// kiểu ListTile phẳng, để hai loại khác nhau rõ ràng.
class AppTile extends StatelessWidget {
  const AppTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.isThreeLine,
    this.dense,
    this.enabled = true,
    this.selected = false,
    this.contentPadding,
    this.minVerticalPadding,
    this.margin,
    this.tileColor,
    this.cardWhenStatic = false,
  });

  /// Mặc định: danh sách cha đã có lề trái/phải (thường 16).
  static const flush = EdgeInsets.symmetric(vertical: 4);

  /// Dùng khi dòng nằm sát mép: bảng chọn dưới đáy, danh sách không lề, trong một thẻ.
  static const inset = EdgeInsets.symmetric(horizontal: 12, vertical: 4);

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final GestureTapCallback? onTap;
  final GestureLongPressCallback? onLongPress;
  final bool? isThreeLine;
  final bool? dense;
  final bool enabled;
  final bool selected;
  final EdgeInsetsGeometry? contentPadding;
  final double? minVerticalPadding;

  /// Khoảng cách quanh ô nổi; mặc định [flush]. Không dùng cho dòng không bấm được.
  final EdgeInsetsGeometry? margin;

  /// Màu nền ô nổi; mặc định [AppColors.tappableTile]. Dùng cho thẻ cảnh báo.
  final Color? tileColor;

  /// Khi không bấm được: vẫn đặt dòng trong một Card phẳng (viền, không bóng) thay vì
  /// ListTile trần. Dùng cho danh sách dạng thẻ mà chỉ một số dòng bấm được.
  final bool cardWhenStatic;

  bool get _tappable => enabled && (onTap != null || onLongPress != null);

  @override
  Widget build(BuildContext context) {
    final tappable = _tappable;
    final padding = tappable && contentPadding == EdgeInsets.zero
        ? const EdgeInsets.symmetric(horizontal: 12)
        : contentPadding;
    final tile = ListTile(
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
      onLongPress: onLongPress,
      isThreeLine: isThreeLine,
      dense: dense,
      enabled: enabled,
      selected: selected,
      contentPadding: padding,
      minVerticalPadding: minVerticalPadding,
      splashColor: tappable ? AppColors.primary.withValues(alpha: 0.12) : null,
    );
    if (!tappable) {
      if (!cardWhenStatic) return tile;
      return Card(margin: margin ?? flush, color: tileColor, child: tile);
    }
    return Padding(
      padding: margin ?? flush,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: _radius, boxShadow: AppColors.cardShadow),
        child: Material(
          // Trộn lên nền trắng để màu trong suốt (thẻ cảnh báo) vẫn đúng màu.
          color: Color.alphaBlend(tileColor ?? AppColors.tappableTile, AppColors.surface),
          surfaceTintColor: Colors.transparent,
          shape: _shape,
          clipBehavior: Clip.antiAlias,
          child: tile,
        ),
      ),
    );
  }

  static final _radius = BorderRadius.circular(14);
  static final _shape = RoundedRectangleBorder(
    borderRadius: _radius,
    side: const BorderSide(color: AppColors.surfaceMuted),
  );
}
