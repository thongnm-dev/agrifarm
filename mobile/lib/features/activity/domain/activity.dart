import '../../../core/sync/sync_state.dart';
import '../../catalog/domain/catalog.dart';

/// Dòng sản phẩm trên form hoạt động.
class ActivityProductDraft {
  const ActivityProductDraft({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitId,
    required this.unitCode,
    required this.baseQuantity,
    required this.baseUnitCode,
    required this.avgCost,
    required this.stockQty,
    this.waterLiters,
    this.dosageNote,
    this.phiDays,
    this.conversions = const [],
  });

  final String productId;
  final String productName;
  final double quantity;
  final String unitId;
  final String unitCode;
  final double baseQuantity;
  final String baseUnitCode;

  /// Giá bình quân kho theo đơn vị gốc ở lần đồng bộ gần nhất.
  final double avgCost;
  final double stockQty;
  final double? waterLiters;
  final String? dosageNote;
  final int? phiDays;
  final List<UnitConversion> conversions;

  String stockLabel(double qty) => formatStock(qty, baseUnitCode, conversions);

  /// Chi phí tạm tính (server chốt giá khi đồng bộ, ADR-017).
  double get provisionalCost => (baseQuantity * avgCost).roundToDouble();
  double get stockAfter => stockQty - baseQuantity;

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'quantity': _dec(quantity),
    'unit_id': unitId,
    'water_liters': waterLiters == null ? null : _dec(waterLiters!),
    'dosage_note': dosageNote,
  };
}

class LaborDraft {
  const LaborDraft({required this.workdays, required this.rateVnd, this.description});
  final double workdays;
  final double rateVnd;
  final String? description;

  double get amount => (workdays * rateVnd).roundToDouble();

  Map<String, dynamic> toJson() => {'workdays': _dec(workdays), 'rate_vnd': _dec(rateVnd), 'description': description};
}

class ActivityDraft {
  const ActivityDraft({
    required this.activityTypeId,
    required this.activityTypeCode,
    required this.activityTypeName,
    required this.performedOn,
    required this.orchardIds,
    required this.orchardNames,
    this.products = const [],
    this.labors = const [],
    this.targetNote,
    this.notes,
    this.growthStageId,
    this.blocks = const [],
  });

  final String activityTypeId;
  final String activityTypeCode;
  final String activityTypeName;
  final String performedOn;
  final List<String> orchardIds;
  final List<String> orchardNames;
  final List<ActivityProductDraft> products;
  final List<LaborDraft> labors;
  final String? targetNote;
  final String? notes;
  final String? growthStageId;

  /// Khu vực đã làm; rỗng = cả vườn. Chỉ dùng khi chọn đúng một vườn.
  final List<({String id, String name})> blocks;

  /// Tên hiển thị trên nhật ký: "Vườn A (Lô 1, Lô 2)".
  String get placeLabel => targetsLabel([
    for (final (i, o) in orchardIds.indexed)
      if (blocks.isEmpty) (orchardId: o, orchard: orchardNames[i], block: null) else
        for (final b in blocks) (orchardId: o, orchard: orchardNames[i], block: b.name),
  ]);

  double get provisionalCost =>
      products.fold<double>(0, (s, p) => s + p.provisionalCost) + labors.fold<double>(0, (s, l) => s + l.amount);

  int? get phiDays =>
      products.map((p) => p.phiDays).whereType<int>().fold<int?>(null, (m, v) => m == null || v > m ? v : m);

  Map<String, dynamic> toJson(String id, {required bool confirm}) => {
    'id': id,
    'activity_type_id': activityTypeId,
    'performed_on': performedOn,
    'targets': [
      for (final o in orchardIds)
        if (blocks.isEmpty) {'orchard_id': o} else for (final b in blocks) {'orchard_id': o, 'block_id': b.id},
    ],
    'products': [for (final p in products) p.toJson()],
    'labors': [for (final l in labors) l.toJson()],
    'target_note': targetNote,
    'notes': notes,
    'growth_stage_template_id': growthStageId,
    'confirm': confirm,
  };
}

/// Gộp các khu của cùng một vườn: "Vườn A (Lô 1, Lô 2), Vườn B".
String targetsLabel(Iterable<({String orchardId, String orchard, String? block})> targets) {
  final names = <String, String>{};
  final blocks = <String, List<String>>{};
  for (final t in targets) {
    names[t.orchardId] = t.orchard;
    final list = blocks.putIfAbsent(t.orchardId, () => []);
    if (t.block != null) list.add(t.block!);
  }
  return [for (final e in names.entries) blocks[e.key]!.isEmpty ? e.value : '${e.value} (${blocks[e.key]!.join(', ')})'].join(', ');
}

class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.typeCode,
    required this.typeName,
    required this.performedOn,
    required this.status,
    required this.orchardNames,
    required this.summary,
    required this.syncState,
    this.totalCost,
    this.provisionalCost,
    this.orchardIds = const [],
  });

  final String id;
  final String typeCode;
  final String typeName;
  final String performedOn;
  final String status;
  final List<String> orchardIds;
  final String orchardNames;
  final String summary;
  final SyncState syncState;
  final double? totalCost;
  final double? provisionalCost;

  bool get isDraft => status == 'DRAFT';
}

/// Số thập phân gửi server: bỏ ".0" thừa.
String _dec(double v) {
  final s = v.toStringAsFixed(3);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
