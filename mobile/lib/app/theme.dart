import 'package:material_ui/material_ui.dart';

/// Token hình ảnh. Từ 2026-12-21 theo mockup đã chốt (ảnh AgriFarm 9 màn hình):
/// xanh lá tươi, thẻ trắng đổ bóng mềm, chữ Be Vietnam Pro.
abstract final class AppColors {
  /// Xanh lá chính (nút, thẻ nổi bật, mục menu đang chọn). Trước 2026-12-21 là xanh rêu #1F5130.
  static const primary = Color(0xFF1E7A2E);
  /// Xanh đậm cho nút chính lớn (Lưu) và chữ trên nền xanh nhạt.
  static const primaryDark = Color(0xFF145A20);
  /// Xanh lá (màu phụ, kết quả tích cực: doanh thu, lợi nhuận, đã đồng bộ).
  static const secondary = Color(0xFF3FA34D);
  /// Nền xanh rất nhạt cho ô biểu tượng, chip trạng thái và thẻ tổng hợp.
  static const greenSoft = Color(0xFFE8F5E9);
  /// Nền hồng nhạt cho thẻ chi phí (mockup Báo cáo tài chính).
  static const redSoft = Color(0xFFFDEEEE);
  /// Bóng mềm của thẻ trắng.
  static const cardShadow = [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4))];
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
  /// Nền của dòng bấm được (AppTile): trắng như mockup; dòng bấm được phân biệt bằng bóng đổ và mũi tên.
  /// (2026-12-17 đến 2026-12-21 là xanh nhạt #EEF6EC.)
  static const tappableTile = Colors.white;
  static const textTertiary = Color(0xFF8A918A);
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

/// Phông chữ của app (assets/fonts, giấy phép OFL), có đủ dấu tiếng Việt.
const appFontFamily = 'BeVietnamPro';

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
    fontFamily: appFontFamily,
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
    // Thẻ trắng không viền, đổ bóng mềm như mockup.
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFECEEEA), space: 1),
    // Vùng chạm tối thiểu ~48 logical pixel (mục 6).
    // Mọi nút giữ chữ trên một dòng (xem oneLineButtonLabel); đệm ngang 16 thay vì 24
    // để hai nút cạnh nhau trên máy 360dp còn đủ chỗ cho nhãn tiếng Việt.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: _buttonPadding,
        textStyle: const TextStyle(fontFamily: appFontFamily, fontSize: 16, fontWeight: FontWeight.w600),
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
        fontFamily: appFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      extendedTextStyle: TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w600, fontSize: 15),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
      labelStyle: TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w700),
      unselectedLabelStyle: TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w500),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      // Nền app trắng: đổ bóng nhẹ để thanh điều hướng tách khỏi nội dung.
      elevation: 3,
      shadowColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      // Mockup: mục đang chọn là biểu tượng và chữ màu xanh, không có nền "viên thuốc".
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: appFontFamily,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    ),
  );
}
