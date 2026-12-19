import 'dart:convert';

/// Hạng mục thu/chi ghi tay (giống server). Không có phân bón/thuốc: vật tư chỉ đi qua kho (ADR-017).
class FinanceCategory {
  const FinanceCategory(this.code, this.kind, this.name);
  final String code;
  final String kind;
  final String name;
}

const financeCategories = [
  FinanceCategory('ELECTRICITY', 'EXPENSE', 'Điện'),
  FinanceCategory('FUEL', 'EXPENSE', 'Xăng dầu'),
  FinanceCategory('WATER', 'EXPENSE', 'Nước'),
  FinanceCategory('SALARY', 'EXPENSE', 'Lương'),
  FinanceCategory('HIRED_LABOR', 'EXPENSE', 'Thuê nhân công'),
  FinanceCategory('REPAIR', 'EXPENSE', 'Sửa chữa, bảo trì'),
  FinanceCategory('LAND_RENT', 'EXPENSE', 'Thuê đất'),
  FinanceCategory('TRANSPORT', 'EXPENSE', 'Vận chuyển'),
  FinanceCategory('OTHER_EXPENSE', 'EXPENSE', 'Chi khác'),
  FinanceCategory('DURIAN_SALE', 'REVENUE', 'Bán sầu riêng (ngoài phiếu bán)'),
  FinanceCategory('OTHER_INCOME', 'REVENUE', 'Thu khác'),
];

const _systemNames = {
  'MATERIAL': 'Vật tư',
  'LABOR': 'Công ghi nhật ký',
  'SALE': 'Bán sầu riêng',
  'STOCK_PURCHASE': 'Mua vật tư nhập kho',
};

String financeCategoryName(String code) =>
    _systemNames[code] ?? financeCategories.where((c) => c.code == code).firstOrNull?.name ?? code;

/// Kỳ xem thu chi (WF-10, WF-26). Mặc định là mùa vụ.
enum FinancePeriod {
  season('season', 'Mùa vụ'),
  month('month', 'Tháng này'),
  quarter('quarter', 'Quý này'),
  year('year', 'Năm nay');

  const FinancePeriod(this.code, this.label);
  final String code;
  final String label;
}

/// Vai trò được xem số tiền (ADR mục 5: công nhân không thấy tiền).
bool canSeeMoney(String role) => role != 'WORKER';
bool canConfirm(String role) => role == 'OWNER' || role == 'MANAGER';

/// Người xem (VIEWER) chỉ đọc; công nhân ghi được bản nháp.
bool canWrite(String role) => role != 'VIEWER';

/// Thành viên, gộp danh mục: chỉ chủ trang trại.
bool canManageFarm(String role) => role == 'OWNER';

const roleLabels = {
  'OWNER': 'Chủ trang trại',
  'MANAGER': 'Quản lý',
  'WORKER': 'Công nhân',
  'VIEWER': 'Người xem',
};

double money(Object? v) => v == null ? 0 : double.tryParse('$v') ?? 0;

/// Tổng thu chi một kỳ, đọc từ /finance/summary hoặc khối summary của /dashboard.
class FinanceSummary {
  const FinanceSummary({
    required this.label,
    required this.revenue,
    required this.expense,
    required this.material,
    required this.labor,
    required this.other,
    required this.profit,
    required this.draftCount,
    this.stockPurchase,
  });

  factory FinanceSummary.fromJson(Map<String, dynamic> j) => FinanceSummary(
    label: (j['scope'] as Map?)?['label'] as String? ?? '',
    revenue: money(j['revenue_vnd']),
    expense: money(j['expense_vnd']),
    material: money(j['material_vnd']),
    labor: money(j['labor_vnd']),
    other: money(j['other_expense_vnd']),
    profit: money(j['profit_vnd']),
    stockPurchase: j['stock_purchase_vnd'] == null ? null : money(j['stock_purchase_vnd']),
    draftCount: (j['draft_count'] as num?)?.toInt() ?? 0,
  );

  final String label;
  final double revenue;
  final double expense;
  final double material;
  final double labor;
  final double other;
  final double profit;
  final double? stockPurchase;
  final int draftCount;
}

class MonthPoint {
  const MonthPoint(this.month, this.expense, this.revenue);
  factory MonthPoint.fromJson(Map<String, dynamic> j) =>
      MonthPoint(j['month'] as String, money(j['expense_vnd']), money(j['revenue_vnd']));
  final String month; // YYYY-MM
  final double expense;
  final double revenue;

  /// "2026-12" → "T12"
  String get shortLabel => 'T${int.tryParse(month.split('-').last) ?? month}';
}

/// Kết quả đọc số liệu tổng hợp: bản mới từ server hoặc bản lưu gần nhất khi mất mạng.
class Cached<T> {
  const Cached(this.value, this.fetchedAt, {this.stale = false});
  final T value;
  final DateTime fetchedAt;
  final bool stale;
}

/// Dòng hàng trên phiếu bán theo kg. Thành tiền làm tròn từng dòng (ADR-017 quy tắc 8).
class SaleLineDraft {
  const SaleLineDraft({required this.gradeId, required this.gradeName, required this.weightKg, required this.unitPrice});
  final String gradeId;
  final String gradeName;
  final double weightKg;
  final double unitPrice;

  double get amount => (weightKg * unitPrice).roundToDouble();

  Map<String, dynamic> toJson() => {
    'grade_id': gradeId,
    'weight_kg': decimalString(weightKg),
    'unit_price_vnd': decimalString(unitPrice),
    'amount_vnd': amount.toStringAsFixed(0),
  };
}

double saleTotal(List<SaleLineDraft> lines) => lines.fold(0, (s, l) => s + l.amount);

/// Số thập phân gửi server: bỏ phần lẻ thừa ("2.500" → "2.5", "3.0" → "3").
String decimalString(double v) {
  final s = v.toStringAsFixed(3);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// Cảnh báo thời gian cách ly tính trên máy khi không gọi được server (WF-09).
class PhiWarning {
  const PhiWarning({required this.productName, required this.performedOn, required this.phiDays});
  final String productName;
  final String performedOn;
  final int phiDays;

  String get safeFrom {
    final d = DateTime.parse(performedOn).add(Duration(days: phiDays));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// Còn trong thời gian cách ly vào ngày [on] (YYYY-MM-DD)?
  bool activeOn(String on) => phiDays > 0 && performedOn.compareTo(on) <= 0 && safeFrom.compareTo(on) > 0;
}

/// Giải mã cột data (JSON) của chứng từ.
Map<String, dynamic> decodeData(String raw) {
  final v = jsonDecode(raw);
  return v is Map<String, dynamic> ? v : <String, dynamic>{};
}
