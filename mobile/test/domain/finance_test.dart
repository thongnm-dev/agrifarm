import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/finance/presentation/report_screen.dart' show compactVnd;
import 'package:agrifarm/features/finance/presentation/transaction_form_screen.dart' show parseVndInput;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('thành tiền phiếu bán làm tròn từng dòng rồi mới cộng', () {
    const lines = [
      SaleLineDraft(gradeId: 'a', gradeName: 'Loại 1', weightKg: 1.255, unitPrice: 1000.4),
      SaleLineDraft(gradeId: 'b', gradeName: 'Loại 2', weightKg: 1.255, unitPrice: 1000.4),
    ];
    expect(lines.first.amount, 1256);
    expect(saleTotal(lines), 2512);
    expect(lines.first.toJson()['weight_kg'], '1.255');
  });

  test('số thập phân gửi server', () {
    expect(decimalString(3), '3');
    expect(decimalString(2.5), '2.5');
    expect(decimalString(0.125), '0.125');
  });

  test('cảnh báo cách ly tính trên máy', () {
    const w = PhiWarning(productName: 'Actara', performedOn: '2026-12-08', phiDays: 7);
    expect(w.safeFrom, '2026-12-15');
    expect(w.activeOn('2026-12-12'), isTrue);
    expect(w.activeOn('2026-12-15'), isFalse);
    expect(w.activeOn('2026-12-07'), isFalse);
  });

  test('đọc số tiền người dùng gõ', () {
    expect(parseVndInput('1.200.000'), 1200000);
    expect(parseVndInput('1200000 đ'), 1200000);
    expect(parseVndInput(''), isNull);
    expect(parseVndInput('0'), isNull);
    expect(compactVnd(48000000), '48 tr');
    expect(compactVnd(25500000), '25,5 tr');
    // Cùng đơn vị "tr" với các dòng bên cạnh (trước đây ra "-566.666đ" giữa các dòng "113,4 tr").
    expect(compactVnd(-566666), '-0,6 tr');
    expect(compactVnd(85000), '85.000đ');
  });

  test('tổng thu chi đọc từ server', () {
    final s = FinanceSummary.fromJson({
      'scope': {'label': 'Vụ 2026'},
      'revenue_vnd': '97000000',
      'expense_vnd': '2520000',
      'material_vnd': '1020000',
      'labor_vnd': '300000',
      'other_expense_vnd': '1200000',
      'profit_vnd': '94480000',
      'stock_purchase_vnd': null,
      'draft_count': 2,
    });
    expect(s.label, 'Vụ 2026');
    expect(s.profit, 94480000);
    expect(s.stockPurchase, isNull);
    expect(s.draftCount, 2);
    expect(financeCategoryName('LABOR'), 'Công ghi nhật ký');
    expect(financeCategories.any((c) => c.code == 'MATERIAL'), isFalse);
  });
}
