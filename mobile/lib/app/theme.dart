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
  static const chartCost = Color(0xFFC85A12);
  static const chartRevenue = secondary;
  static const textPrimary = Color(0xFF1A1F1A);
  static const textSecondary = Color(0xFF5B635B);
  static const outline = Color(0xFFDAD7CC);
  /// Viền ô nhập: 3,5:1 trên nền trắng (WCAG yêu cầu 3:1 cho ranh giới ô nhập); [outline] chỉ để trang trí.
  static const inputOutline = Color(0xFF858C85);
  /// Nền của dòng bấm được (AppTile): trắng như mockup; dòng bấm được phân biệt bằng bóng đổ và mũi tên.
  /// (2026-12-17 đến 2026-12-21 là xanh nhạt #EEF6EC.)
  static const tappableTile = Colors.white;
  static const textTertiary = Color(0xFF8A918A);

  /// Chữ và biểu tượng nhỏ mang màu trạng thái. [secondary], [warning], [chartCost] chỉ đạt 2,4–4,3:1
  /// trên nền trắng hoặc nền nhạt cùng màu; các màu dưới đây đạt từ 4,5:1 (WCAG AA).
  static const successText = primaryDark;
  static const warningText = Color(0xFF8A5A00);
  static const costText = Color(0xFFB4480C);
  static const info = Color(0xFF1565C0);

  /// Nền nhạt của ghi chú cần để ý (bản nháp, đang mất mạng).
  static const warningSoft = Color(0xFFFFF6E0);

  /// Nền ô chìm: thanh chọn dạng tab, ô tìm kiếm.
  static const surfaceMuted = Color(0xFFF3F5F1);

  /// Nước: độ ẩm, mưa, tưới.
  static const water = Color(0xFF3D8BD9);
  static const waterSoft = Color(0xFFE6F1FC);
  static const waterTile = Color(0xFFF3F8FE);

  /// Nhiệt độ.
  static const heat = Color(0xFFE5533D);
  static const heatSoft = Color(0xFFFDECEA);
  static const heatTile = Color(0xFFFFF6F5);

  /// Rãnh nền của vòng đo và thanh tỷ lệ.
  static const track = Color(0xFFE6EAE4);

  /// Đường nối các mốc trong nhật ký.
  static const timeline = Color(0xFFDCE8D9);

  /// Đường kẻ ngăn giữa các dòng.
  static const divider = Color(0xFFECEEEA);

  /// Bóng của thẻ nền xanh nổi bật.
  static const heroShadow = [BoxShadow(color: Color(0x331E7A2E), blurRadius: 16, offset: Offset(0, 6))];

  /// Lớp tối dần phủ dưới chữ trắng trên ảnh vườn.
  static const photoScrim = [Color(0x00000000), Color(0x8C000000), Color(0xB3000000)];

  /// Biểu tượng loại việc trong nhật ký.
  static const spray = Color(0xFF2E9E5B);
  static const fertilize = Color(0xFF6A9E1F);
  static const root = Color(0xFF8D6E63);
  static const flower = Color(0xFFD9728A);

  /// Thời tiết: nắng, mây, dông, tuyết và nền trời.
  static const sun = Color(0xFFF5A623);
  static const cloud = Color(0xFF7C93A6);
  static const storm = Color(0xFF6A5ACD);
  static const snow = Color(0xFF90A4AE);
  static const sky = [Color(0xFFCFE8FA), Color(0xFFF2F8FD)];

  /// Các phần của biểu đồ tròn, theo thứ tự.
  static const chartSeries = [chartCost, Color(0xFF2E7D32), info, Color(0xFF8E24AA), Color(0xFF6D4C41)];

  /// Cơ cấu chi phí: vật tư, nhân công, khác.
  static const chartCostParts = [chartCost, Color(0xFF3F7FBF), Color(0xFF9E9E8E)];

  /// Màu chữ đọc được ứng với một màu trạng thái; màu khác giữ nguyên.
  static Color readable(Color c) => c == warning
      ? warningText
      : c == secondary
      ? successText
      : c == chartCost
      ? costText
      : c;
}

/// Cỡ nút. Chỉ có hai chiều cao: 52 cho nút của form (theme đặt sẵn, rộng hết dòng) và 48 cho nút
/// trong hộp thoại, trong thẻ, trong dòng. Không đặt `minimumSize` riêng ở từng màn.
abstract final class AppButtons {
  static const form = Size.fromHeight(52);
  static const inline = Size(80, 48);

  /// Nút nằm trong dòng, thẻ hoặc hộp thoại: theme cho nút rộng hết màn hình nên phải thu lại.
  static final filled = FilledButton.styleFrom(minimumSize: inline);
  static final outlined = OutlinedButton.styleFrom(minimumSize: inline);

  /// Việc khó hoàn tác: xóa, hủy, gỡ.
  static final danger = FilledButton.styleFrom(minimumSize: inline, backgroundColor: AppColors.error);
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

/// Thang cỡ chữ của app. Mọi `fontSize` lấy từ đây; đổi cỡ toàn app thì chỉ sửa ở lớp này.
/// Tám vai trò thay cho 16 cỡ viết tay trước 2026-12-24.
abstract final class AppText {
  /// Số lớn trên thẻ nổi bật (tổng chi phí, nhiệt độ, độ ẩm).
  static const display = 28.0;

  /// Tiêu đề tab, lời chào, tên bản ghi ở đầu màn chi tiết.
  static const headline = 22.0;

  /// Tiêu đề màn, tổng tiền.
  static const title = 18.0;

  /// Tiêu đề khối, tên trong danh sách, chữ trên nút lớn.
  static const titleSmall = 16.0;

  /// Nội dung.
  static const body = 15.0;

  /// Chip, tab, liên kết.
  static const label = 15.0;

  /// Dòng phụ, chú thích, nhãn trạng thái. Câu cho người dùng đọc không nhỏ hơn cỡ này.
  static const caption = 13.0;

  /// Nhãn trục, chú giải biểu đồ, thanh điều hướng, số trên huy hiệu. Cỡ nhỏ nhất của app.
  static const chart = 12.0;

  /// Dòng phụ màu xám, kiểu dùng nhiều nhất.
  static const muted = TextStyle(fontSize: caption, color: AppColors.textSecondary);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.secondary,
    surface: AppColors.surface,
    error: AppColors.error,
  ).copyWith(
    // Màu Material 3 tự sinh từ xanh lá ám xanh rêu lên hộp thoại, bảng trượt, menu và thanh tiêu đề
    // khi cuộn. App dùng nền trắng và phân lớp bằng bóng đổ.
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainerHighest: AppColors.surfaceMuted,
    secondaryContainer: AppColors.greenSoft,
    onSecondaryContainer: AppColors.primaryDark,
    tertiaryContainer: AppColors.greenSoft,
    onTertiaryContainer: AppColors.primaryDark,
  );
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
  );
  // Theo AppText. Chữ thân và dòng phụ lớn hơn mặc định Material một bậc (14→15, 12→13): người dùng
  // chính là nông dân lớn tuổi, đọc ngoài nắng.
  final applied = base.textTheme.apply(
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );
  final text = applied.copyWith(
    headlineMedium: applied.headlineMedium?.copyWith(fontSize: AppText.display),
    headlineSmall: applied.headlineSmall?.copyWith(fontSize: AppText.headline),
    titleLarge: applied.titleLarge?.copyWith(fontSize: AppText.title),
    titleMedium: applied.titleMedium?.copyWith(fontSize: AppText.titleSmall),
    titleSmall: applied.titleSmall?.copyWith(fontSize: AppText.label),
    bodyLarge: applied.bodyLarge?.copyWith(fontSize: AppText.titleSmall),
    bodyMedium: applied.bodyMedium?.copyWith(fontSize: AppText.body),
    bodySmall: applied.bodySmall?.copyWith(fontSize: AppText.caption),
    labelLarge: applied.labelLarge?.copyWith(fontSize: AppText.label),
    labelMedium: applied.labelMedium?.copyWith(fontSize: AppText.chart),
    labelSmall: applied.labelSmall?.copyWith(fontSize: AppText.chart),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppText.title,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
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
    // "Đang chọn" ở mọi nơi (chip, nút phân đoạn, tab loại việc) là nền xanh chữ trắng, không dấu tích:
    // dấu tích làm chip đổi bề ngang và đẩy các chip sau.
    chipTheme: ChipThemeData(
      showCheckmark: false,
      color: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.surface,
      ),
      labelStyle: TextStyle(
        fontFamily: appFontFamily,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.textPrimary,
        ),
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: appFontFamily,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      side: const BorderSide(color: AppColors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.divider, space: 1),
    // Vùng chạm tối thiểu ~48 logical pixel (mục 6).
    // Mọi nút giữ chữ trên một dòng (xem oneLineButtonLabel); đệm ngang 16 thay vì 24
    // để hai nút cạnh nhau trên máy 360dp còn đủ chỗ cho nhãn tiếng Việt.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: AppButtons.form,
        padding: _buttonPadding,
        textStyle: const TextStyle(fontFamily: appFontFamily, fontSize: AppText.titleSmall, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ).copyWith(foregroundBuilder: oneLineButtonLabel),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: AppButtons.form,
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
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.primary,
        selectedForegroundColor: Colors.white,
        side: const BorderSide(color: AppColors.outline),
      ).copyWith(foregroundBuilder: oneLineButtonLabel),
    ),
    inputDecorationTheme: InputDecorationTheme(
      // Dòng gợi ý/lỗi dưới ô nhập được xuống dòng: mặc định chỉ 1 dòng nên câu dài bị cắt "…".
      helperMaxLines: 6,
      errorMaxLines: 3,
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.inputOutline),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    // Chữ cuối dòng danh sách (thường là số tiền, số kg, %) mặc định của Material 3 chỉ 11sp,
    // nhỏ hơn cả dòng phụ; nâng lên 14sp đậm vì đây là con số người dùng cần đọc nhất.
    listTileTheme: const ListTileThemeData(
      leadingAndTrailingTextStyle: TextStyle(
        fontFamily: appFontFamily,
        fontSize: AppText.label,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      extendedTextStyle: TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w600, fontSize: AppText.label),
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
          fontSize: AppText.chart,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    ),
  );
}
