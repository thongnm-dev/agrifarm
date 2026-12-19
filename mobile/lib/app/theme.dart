import 'package:material_ui/material_ui.dart';

/// Token hình ảnh theo UI_UX_WIREFRAMES.md mục 6.
abstract final class AppColors {
  /// Xanh nông nghiệp đậm (màu chính).
  static const primary = Color(0xFF1F5130);
  /// Xanh lá (màu phụ, kết quả tích cực: doanh thu, lợi nhuận, đã đồng bộ).
  static const secondary = Color(0xFF3F9142);
  /// Nền màn hình: trắng (trước 2026-12-17 là trắng ngà #F8F6EF).
  static const background = Colors.white;
  static const surface = Colors.white;
  /// Cảnh báo: vàng hổ phách.
  static const warning = Color(0xFFD99A06);
  static const error = Color(0xFFC62828);
  /// Chi phí trên biểu đồ: cam, khác rõ màu hổ phách cảnh báo.
  static const chartCost = Color(0xFFE0641B);
  static const chartRevenue = secondary;
  static const textPrimary = Color(0xFF1A1F1A);
  static const textSecondary = Color(0xFF5B635B);
  static const outline = Color(0xFFDAD7CC);
  /// Nền của dòng bấm được (AppTile): xanh lá rất nhạt, nổi trên nền trắng ngà và thẻ trắng.
  static const tappableTile = Color(0xFFEEF6EC);
}

const _buttonPadding = EdgeInsets.symmetric(horizontal: 16);

/// Nhãn nút luôn nằm trên một dòng: không xuống dòng, nếu thiếu chỗ thì thu nhỏ
/// vừa khung thay vì ngắt chữ. Dùng làm `foregroundBuilder` cho mọi loại nút trong theme;
/// nút tự đặt `style` vẫn được hưởng vì style riêng được gộp với style của theme.
Widget oneLineButtonLabel(BuildContext context, Set<WidgetState> states, Widget? child) {
  if (child == null) return const SizedBox.shrink();
  return FittedBox(
    fit: BoxFit.scaleDown,
    child: DefaultTextStyle.merge(softWrap: false, maxLines: 1, child: child),
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.secondary,
    surface: AppColors.surface,
    error: AppColors.error,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
  );
  // Chữ thân lớn hơn mặc định Material một bậc (14→15, 12→13): người dùng chính là nông dân lớn tuổi,
  // đọc ngoài nắng; dòng phụ của danh sách và chữ mô tả dùng các cỡ này.
  final applied = base.textTheme.apply(
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );
  final text = applied.copyWith(
    bodyMedium: applied.bodyMedium?.copyWith(fontSize: 15),
    bodySmall: applied.bodySmall?.copyWith(fontSize: 13),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.outline),
      ),
    ),
    // Vùng chạm tối thiểu ~48 logical pixel (mục 6).
    // Mọi nút giữ chữ trên một dòng (xem oneLineButtonLabel); đệm ngang 16 thay vì 24
    // để hai nút cạnh nhau trên máy 360dp còn đủ chỗ cho nhãn tiếng Việt.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: _buttonPadding,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ).copyWith(foregroundBuilder: oneLineButtonLabel),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: _buttonPadding,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ).copyWith(foregroundBuilder: oneLineButtonLabel),
    ),
    textButtonTheme: const TextButtonThemeData(
      style: ButtonStyle(foregroundBuilder: oneLineButtonLabel),
    ),
    elevatedButtonTheme: const ElevatedButtonThemeData(
      style: ButtonStyle(foregroundBuilder: oneLineButtonLabel),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(foregroundBuilder: oneLineButtonLabel),
    ),
    inputDecorationTheme: InputDecorationTheme(
      // Dòng gợi ý/lỗi dưới ô nhập được xuống dòng: mặc định chỉ 1 dòng nên câu dài bị cắt "…".
      helperMaxLines: 3,
      errorMaxLines: 3,
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    // Chữ cuối dòng danh sách (thường là số tiền, số kg, %) mặc định của Material 3 chỉ 11sp,
    // nhỏ hơn cả dòng phụ; nâng lên 14sp đậm vì đây là con số người dùng cần đọc nhất.
    listTileTheme: const ListTileThemeData(
      leadingAndTrailingTextStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      // Nền app trắng: đổ bóng nhẹ để thanh điều hướng tách khỏi nội dung.
      elevation: 3,
      shadowColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.primary.withValues(alpha: 0.12),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
