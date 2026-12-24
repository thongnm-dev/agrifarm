import 'dart:convert';

import '../../../core/util/formatters.dart';

class CatalogEntry {
  const CatalogEntry({required this.id, required this.name, this.code, this.sortOrder = 0});
  final String id;
  final String? code;
  final String name;
  final int sortOrder;
}

class UnitInfo {
  const UnitInfo({required this.id, required this.code, required this.name, required this.dimension});
  final String id;
  final String code;
  final String name;
  final String dimension;
}

class UnitConversion {
  const UnitConversion({required this.unitId, required this.unitCode, required this.factorToBase});
  final String unitId;
  final String unitCode;
  final double factorToBase;

  Map<String, dynamic> toJson() => {'unit_id': unitId, 'unit_code': unitCode, 'factor_to_base': '$factorToBase'};

  static List<UnitConversion> listFromJson(String raw) => (jsonDecode(raw) as List)
      .cast<Map<String, dynamic>>()
      .map(
        (c) => UnitConversion(
          unitId: c['unit_id'] as String,
          unitCode: c['unit_code'] as String,
          factorToBase: double.parse('${c['factor_to_base']}'),
        ),
      )
      .toList();
}

/// Số lượng trong kho theo cách người mua hình dung: "5 kg (50 gói)" thay vì "5.000 g".
/// Từ 1.000 g hay 1.000 ml thì đổi sang kg, lít; có quy cách đóng gói thì kèm số gói, bao, chai.
String formatStock(double qty, String? baseUnitCode, [List<UnitConversion> conversions = const []]) {
  final pack = formatPacks(qty, conversions);
  final main = formatBigQty(qty, baseUnitCode);
  return pack == null ? main : '$main ($pack)';
}

/// Số gói, bao... tương ứng; null khi không có quy cách hoặc chưa đủ một gói.
String? formatPacks(double qty, List<UnitConversion> conversions) {
  // Đủ một bao thì đếm bằng bao, không đủ thì xuống gói nhỏ hơn.
  final packs = conversions.where((c) => c.factorToBase > 0 && qty.abs() >= c.factorToBase).toList()
    ..sort((a, b) => b.factorToBase.compareTo(a.factorToBase));
  if (packs.isEmpty) return null;
  final n = qty / packs.first.factorToBase;
  final shown = (n * 10).round() / 10;
  final approx = (n - shown).abs() > 1e-6 ? 'khoảng ' : '';
  return '$approx${formatQty(shown)} ${unitLabel(packs.first.unitCode)}';
}

class ProductInfo {
  const ProductInfo({
    required this.id,
    required this.name,
    required this.categoryId,
    this.categoryCode,
    this.baseUnitId,
    this.baseUnitCode,
    this.stockQty = 0,
    this.avgCost = 0,
    this.conversions = const [],
    this.phiDays,
    this.formulation,
    this.activeIngredient,
    this.serverVersion,
    this.pendingSync = false,
  });

  final String id;
  final String name;
  final String categoryId;
  final String? categoryCode;
  final String? baseUnitId;
  final String? baseUnitCode;
  final double stockQty;
  final double avgCost;
  final List<UnitConversion> conversions;
  final int? phiDays;
  final String? formulation;
  final String? activeIngredient;
  final int? serverVersion;
  final bool pendingSync;

  /// "5 kg (50 gói)".
  String get stockText => qtyText(stockQty);
  String qtyText(double qty) => formatStock(qty, baseUnitCode, conversions);

  bool get isPesticide => categoryCode == 'PESTICIDE';

  /// Hệ số quy đổi 1 [unitId] về đơn vị gốc; null nếu không quy đổi được.
  double? factorFor(String unitId, List<UnitInfo> units) {
    if (unitId == baseUnitId) return 1;
    for (final c in conversions) {
      if (c.unitId == unitId) return c.factorToBase;
    }
    UnitInfo? find(String? id) {
      for (final u in units) {
        if (u.id == id) return u;
      }
      return null;
    }

    final u = find(unitId), b = find(baseUnitId);
    if (u == null || b == null || u.dimension != b.dimension || u.dimension == 'COUNT') return null;
    const canonical = {'g': 1.0, 'kg': 1000.0, 'ta': 100000.0, 'tan': 1000000.0, 'ml': 1.0, 'l': 1000.0};
    final cu = canonical[u.code], cb = canonical[b.code];
    if (cu == null || cb == null) return null;
    return cu / cb;
  }
}

/// Gợi ý đơn vị gốc theo nhóm và dạng thuốc (WF-22), giống phía server.
String suggestBaseUnitCode(String? categoryCode, String? formulation) {
  const liquid = {'EC', 'SC', 'SL', 'EW', 'ME', 'OD', 'SE', 'CS'};
  const solid = {'WP', 'WG', 'WDG', 'SP', 'GR', 'DP', 'SG'};
  final f = (formulation ?? '').trim().toUpperCase();
  if (liquid.contains(f)) return 'ml';
  if (solid.contains(f)) return 'g';
  switch (categoryCode) {
    case 'PESTICIDE':
    case 'GROWTH_REGULATOR':
      return 'ml';
    case 'TOOL':
    case 'OTHER':
      return 'cai';
    default:
      return 'kg';
  }
}
