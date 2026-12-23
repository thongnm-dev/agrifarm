import 'dart:convert';
import 'dart:math' as math;

import '../../../core/database/app_database.dart' as db;
import '../../../core/util/formatters.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../finance/data/finance_repository.dart' show LedgerKind;
import '../../finance/domain/finance.dart';
import 'local_farm.dart';

/// Một lần nhập hoặc xuất kho theo đơn vị gốc: nhập dương, xuất âm.
class LocalMove {
  LocalMove(this.type, this.productId, this.date, this.quantity, {this.amount = 0, this.orchardId, this.activityId, this.lotCode, this.reason});
  final String type; // OPENING | RECEIPT | ADJUSTMENT (kiểm kê) | ISSUE
  final String productId;
  final String date;
  final double quantity;
  double amount;
  final String? orchardId;
  final String? activityId;
  final String? lotCode;
  final String? reason;
}

/// Một khoản thu hoặc chi đã ghi nhận. orchardId null = chung trang trại.
class LocalEntry {
  const LocalEntry(this.kind, this.category, this.amount, this.date, {this.orchardId, this.productId, this.activityId, this.allocated = false});
  final String kind; // REVENUE | EXPENSE
  final String category;
  final double amount;
  final String date;
  final String? orchardId;
  final String? productId;
  final String? activityId;
  final bool allocated;
}

/// Kỳ xem số liệu, cùng cách tính với server (backend/internal/finance/scope.go).
class LocalScope {
  const LocalScope(this.period, this.from, this.to, this.label, {this.orchardId, this.cycles = const {}});
  final String period;
  final String from;
  final String to;
  final String label;
  final String? orchardId;

  /// Mùa vụ được tính, theo vườn (chỉ khi period = season).
  final Map<String, db.CropCycle> cycles;
}

/// Sổ sách tính ngay trên máy cho người dùng không đăng nhập: tồn kho và giá bình quân, chi phí hoạt động,
/// tổng thu chi, báo cáo. Quy tắc giống server (ADR-017) để số không đổi khi chuyển dữ liệu lên tài khoản:
/// chỉ tính bản đã xác nhận, vật tư tính vào chi phí khi dùng, khoản chi chung chia cho các vườn.
class LocalBooks {
  LocalBooks._(this.farmId, this.now, this._d);

  static Future<LocalBooks> load(db.AppDatabase d, String farmId, {DateTime? now}) async {
    final data = (
      orchards: await (d.select(d.orchards)..where((t) => t.farmId.equals(farmId))).get(),
      blocks: await (d.select(d.orchardBlocks)..where((t) => t.farmId.equals(farmId))).get(),
      cycles: await (d.select(d.cropCycles)..where((t) => t.farmId.equals(farmId))).get(),
      activities: await (d.select(d.activities)..where((t) => t.farmId.equals(farmId))).get(),
      ledger: await (d.select(d.ledgerRecords)..where((t) => t.farmId.equals(farmId))).get(),
      products: await (d.select(d.products)..where((t) => t.farmId.equals(farmId))).get(),
      categories: await (d.select(d.catalogItems)..where((t) => t.farmId.equals(farmId))).get(),
      units: await d.select(d.units).get(),
      purchases: await d.localPurchases(farmId),
      counts: await d.localStockCounts(farmId),
    );
    return LocalBooks._(farmId, now ?? DateTime.now(), data).._build();
  }

  final String farmId;
  final DateTime now;
  final _Data _d;

  final List<LocalMove> moves = [];
  final List<LocalEntry> _raw = [];

  /// Tồn và giá bình quân theo sản phẩm.
  final Map<String, ({double qty, double avgCost})> stock = {};

  /// Các khoản thu chi sau khi chia khoản chi chung cho từng vườn.
  late final List<LocalEntry> entries;

  late final Map<String, ProductInfo> _products = {for (final p in _d.products) p.id: CatalogRepository.toProduct(p)};
  late final List<UnitInfo> _units = [
    for (final u in _d.units) UnitInfo(id: u.id, code: u.code, name: u.name, dimension: u.dimension),
  ];
  late final Map<String, String> orchardNames = {for (final o in _d.orchards) o.id: o.name};
  late final List<db.Orchard> _activeOrchards = _d.orchards.where((o) => o.status != 'ARCHIVED').toList();

  String? productName(String id) => _products[id]?.name;
  String? unitCode(String id) => _units.where((u) => u.id == id).firstOrNull?.code;

  double _base(String productId, double qty, String? unitId) =>
      unitId == null ? qty : qty * (_products[productId]?.factorFor(unitId, _units) ?? 1);

  double _area(String orchardId) {
    final own = double.tryParse(_d.orchards.where((o) => o.id == orchardId).firstOrNull?.areaHa ?? '') ?? 0;
    if (own > 0) return own;
    return _d.blocks.where((b) => b.orchardId == orchardId).fold(0, (s, b) => s + (double.tryParse(b.areaHa ?? '') ?? 0));
  }

  double _blockArea(String blockId) =>
      double.tryParse(_d.blocks.where((b) => b.id == blockId).firstOrNull?.areaHa ?? '') ?? 0;

  void _build() {
    for (final p in _d.purchases) {
      if (p.body['confirm'] != true) continue;
      for (final l in _list(p.body['items'])) {
        final id = l['product_id'] as String;
        moves.add(LocalMove(
          p.body['is_opening_balance'] == true ? 'OPENING' : 'RECEIPT',
          id,
          p.body['purchased_on'] as String,
          _base(id, money(l['quantity']), l['unit_id'] as String?),
          amount: purchaseLineAmount(l),
          lotCode: l['lot_code'] as String?,
        ));
      }
    }
    for (final c in _d.counts) {
      moves.add(LocalMove('ADJUSTMENT', c['product_id'] as String, c['counted_on'] as String, money(c['local_diff']),
          reason: c['reason'] as String?));
    }
    for (final a in _d.activities.where((a) => a.status == 'CONFIRMED')) {
      final p = jsonDecode(a.payload) as Map<String, dynamic>;
      final targets = [
        for (final t in _list(p['targets'])) (orchard: t['orchard_id'] as String, block: t['block_id'] as String?),
      ];
      if (targets.isEmpty) continue;
      // Chia theo diện tích; có vườn chưa ghi diện tích thì chia đều. Làm tròn như server (tỷ lệ 6 số lẻ,
      // lượng dùng 3 số lẻ) để số tiền không đổi sau khi chuyển lên tài khoản.
      final areas = [for (final t in targets) t.block == null ? _area(t.orchard) : _blockArea(t.block!)];
      final weights = _split(1, areas.every((v) => v > 0) ? areas : [for (final _ in targets) 1.0], 1e6);
      for (final l in _list(p['products'])) {
        final id = l['product_id'] as String;
        final parts = _split(_base(id, money(l['quantity']), l['unit_id'] as String?), weights, 1e3);
        for (final (i, t) in targets.indexed) {
          moves.add(LocalMove('ISSUE', id, a.performedOn, -parts[i], orchardId: t.orchard, activityId: a.id));
        }
      }
      for (final l in _list(p['labors'])) {
        final parts = _split((money(l['workdays']) * money(l['rate_vnd'])).roundToDouble(), weights, 1);
        for (final (i, t) in targets.indexed) {
          _raw.add(LocalEntry('EXPENSE', 'LABOR', parts[i], a.performedOn, orchardId: t.orchard, activityId: a.id));
        }
      }
    }
    _cost();
    for (final r in _d.ledger.where((r) => r.status == 'CONFIRMED')) {
      if (r.kind == LedgerKind.sale) {
        _raw.add(LocalEntry('REVENUE', 'SALE', money(r.amount), r.occurredOn, orchardId: r.orchardId));
      } else if (r.kind == LedgerKind.financeTxn) {
        final data = jsonDecode(r.data) as Map<String, dynamic>;
        _raw.add(LocalEntry(
          r.direction == 'IN' ? 'REVENUE' : 'EXPENSE',
          data['category'] as String? ?? 'OTHER_EXPENSE',
          money(r.amount),
          r.occurredOn,
          orchardId: r.orchardId,
        ));
      }
    }
    entries = _allocate(_raw);
  }

  /// Bình quân gia quyền di động từng sản phẩm (backend/internal/inventory/costing.go).
  void _cost() {
    const rank = {'OPENING': 0, 'RECEIPT': 1, 'ADJUSTMENT': 2, 'ISSUE': 3};
    final byProduct = <String, List<LocalMove>>{};
    for (final (_, m) in moves.indexed.toList()
      ..sort((a, b) {
        final byDate = a.$2.date.compareTo(b.$2.date);
        if (byDate != 0) return byDate;
        final byType = rank[a.$2.type]!.compareTo(rank[b.$2.type]!);
        return byType != 0 ? byType : a.$1.compareTo(b.$1);
      })) {
      (byProduct[m.productId] ??= []).add(m);
    }
    for (final e in byProduct.entries) {
      final firstIn = e.value.where((m) => m.quantity > 0 && (m.type == 'OPENING' || m.type == 'RECEIPT')).firstOrNull;
      // Dùng trước khi có phiếu nhập: tạm lấy đơn giá của lần nhập đầu tiên phía sau.
      final fallback = firstIn == null ? 0.0 : _round4(firstIn.amount / firstIn.quantity);
      var qty = 0.0, avg = 0.0, hasIn = false;
      for (final m in e.value) {
        if (m.type == 'ADJUSTMENT') {
          // Kiểm kê chỉ đổi số lượng, giá bình quân giữ nguyên và không tính vào chi phí vườn (giống server).
        } else if (m.type != 'ISSUE') {
          if (qty > 0) {
            avg = _round4((qty * avg + m.amount) / (qty + m.quantity));
          } else if (m.quantity > 0) {
            avg = _round4(m.amount / m.quantity);
          }
          hasIn = true;
        } else {
          m.amount = (m.quantity.abs() * (hasIn ? avg : fallback)).roundToDouble();
          _raw.add(LocalEntry('EXPENSE', 'MATERIAL', m.amount, m.date,
              orchardId: m.orchardId, productId: m.productId, activityId: m.activityId));
        }
        qty += m.quantity;
      }
      stock[e.key] = (qty: (qty * 1e6).roundToDouble() / 1e6, avgCost: avg);
    }
  }

  /// Chia khoản chi chung cho các vườn: theo diện tích, thiếu thì theo số cây, thiếu nữa thì chia đều.
  String _basis = '';
  List<LocalEntry> _allocate(List<LocalEntry> all) {
    if (_activeOrchards.isEmpty) return all;
    double sum(List<double> w) => w.fold(0, (s, v) => s + v);
    var weights = [for (final o in _activeOrchards) double.tryParse(o.areaHa ?? '') ?? 0.0];
    _basis = 'Theo diện tích';
    if (sum(weights) <= 0) {
      weights = [for (final o in _activeOrchards) o.treeCount.toDouble()];
      _basis = 'Theo số cây';
    }
    if (sum(weights) <= 0) {
      weights = [for (final _ in _activeOrchards) 1.0];
      _basis = 'Chia đều (chưa có diện tích hoặc số cây)';
    }
    return [
      for (final e in all)
        if (e.kind != 'EXPENSE' || e.orchardId != null)
          e
        else
          for (final (i, part) in _split(e.amount, weights, 1).indexed)
            if (weights[i] > 0)
              LocalEntry(e.kind, e.category, part, e.date, orchardId: _activeOrchards[i].id, allocated: true),
    ];
  }

  /// Chi phí từng hoạt động đã xác nhận (vật tư + công).
  Map<String, double> activityCosts({String? orchardId}) {
    final out = <String, double>{};
    for (final e in _raw) {
      if (e.activityId == null || (orchardId != null && e.orchardId != orchardId)) continue;
      out[e.activityId!] = (out[e.activityId!] ?? 0) + e.amount;
    }
    return out;
  }

  // -------------------------------------------------------------------------
  // Kỳ
  // -------------------------------------------------------------------------

  LocalScope scope(String period, {String? orchardId}) {
    final today = isoDate(now);
    String month(int offset) => isoDate(DateTime(now.year, now.month + offset));
    switch (period) {
      case 'month':
        return LocalScope(period, month(0), today, 'Tháng này', orchardId: orchardId);
      case 'quarter':
        return LocalScope(period, month(-((now.month - 1) % 3)), today, 'Quý này', orchardId: orchardId);
      case 'year':
        return LocalScope(period, '${now.year}-01-01', today, 'Năm nay', orchardId: orchardId);
      case 'last6m':
        return LocalScope(period, month(-5), today, '6 tháng gần nhất', orchardId: orchardId);
    }
    final cycles = <String, db.CropCycle>{};
    for (final c in _d.cycles) {
      if ((orchardId != null && c.orchardId != orchardId) || c.startDate.compareTo(today) > 0) continue;
      final cur = cycles[c.orchardId];
      if (cur == null || _newer(c, cur)) cycles[c.orchardId] = c;
    }
    if (cycles.isEmpty) return LocalScope('year', '${now.year}-01-01', today, 'Năm ${now.year}', orchardId: orchardId);
    final from = cycles.values.map((c) => c.startDate).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    final to = cycles.values.map((c) => c.endDate ?? today).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    return LocalScope('season', from, to, cycles.length == 1 ? cycles.values.first.name : 'Mùa vụ hiện tại',
        orchardId: orchardId, cycles: cycles);
  }

  static bool _newer(db.CropCycle a, db.CropCycle b) {
    final ao = a.status == 'OPEN', bo = b.status == 'OPEN';
    return ao != bo ? ao : a.startDate.compareTo(b.startDate) > 0;
  }

  /// Mùa vụ của vườn chứa ngày [date].
  db.CropCycle? _cycleAt(String orchardId, String date) {
    db.CropCycle? best;
    for (final c in _d.cycles) {
      if (c.orchardId != orchardId || c.startDate.compareTo(date) > 0) continue;
      if (c.endDate != null && c.endDate!.compareTo(date) < 0) continue;
      if (best == null || _newer(c, best)) best = c;
    }
    return best;
  }

  bool _inScope(LocalScope s, String? orchardId, String date, {bool allocated = false}) {
    if (s.orchardId != null && orchardId != s.orchardId) return false;
    if (s.cycles.isNotEmpty && orchardId != null && !allocated) {
      final c = _cycleAt(orchardId, date);
      if (c != null) return s.cycles[orchardId]?.id == c.id;
    }
    return date.compareTo(s.from) >= 0 && date.compareTo(s.to) <= 0;
  }

  Iterable<LocalEntry> _entriesIn(LocalScope s) =>
      entries.where((e) => _inScope(s, e.orchardId, e.date, allocated: e.allocated));

  // -------------------------------------------------------------------------
  // Số liệu, cùng dạng JSON với server
  // -------------------------------------------------------------------------

  static double _sum(Iterable<LocalEntry> es) => es.fold(0, (s, e) => s + e.amount);

  Map<String, dynamic> summary(LocalScope s) {
    final es = _entriesIn(s).toList();
    final costs = es.where((e) => e.kind == 'EXPENSE').toList();
    final revenue = _sum(es.where((e) => e.kind == 'REVENUE'));
    final expense = _sum(costs);
    final material = _sum(costs.where((e) => e.category == 'MATERIAL'));
    final labor = _sum(costs.where((e) => e.category == 'LABOR' || e.category == 'HIRED_LABOR'));
    return {
      'scope': {'period': s.period, 'from': s.from, 'to': s.to, 'label': s.label, 'orchard_id': s.orchardId},
      'revenue_vnd': revenue,
      'expense_vnd': expense,
      'material_vnd': material,
      'labor_vnd': labor,
      'other_expense_vnd': expense - material - labor,
      'profit_vnd': revenue - expense,
      'stock_purchase_vnd': s.orchardId != null
          ? null
          : moves
              .where((m) => m.type == 'RECEIPT' && m.date.compareTo(s.from) >= 0 && m.date.compareTo(s.to) <= 0)
              .fold<double>(0, (sum, m) => sum + m.amount),
      if (s.orchardId != null) 'allocated_vnd': _sum(es.where((e) => e.allocated)),
      if (s.orchardId != null) 'allocation_basis': [_basis],
      'draft_count': draftCount(s.orchardId),
    };
  }

  int draftCount(String? orchardId) =>
      _d.activities.where((a) => a.status == 'DRAFT' && (orchardId == null || a.orchardIds.contains('"$orchardId"'))).length +
      _d.ledger.where((r) => r.status == 'DRAFT' && (orchardId == null || r.orchardId == orchardId)).length +
      (orchardId == null ? _d.purchases.where((p) => p.body['confirm'] != true).length : 0);

  /// Chi phí và doanh thu theo tháng, tối đa 12 tháng cuối của kỳ.
  List<Map<String, dynamic>> monthly(LocalScope s) {
    final from = DateTime.parse(s.from), to = DateTime.parse(s.to);
    final earliest = DateTime(to.year, to.month - 11);
    var m = DateTime(from.year, from.month);
    if (m.isBefore(earliest)) m = earliest;
    final points = <String, Map<String, dynamic>>{};
    for (; !m.isAfter(to); m = DateTime(m.year, m.month + 1)) {
      final key = isoDate(m).substring(0, 7);
      points[key] = {'month': key, 'expense_vnd': 0.0, 'revenue_vnd': 0.0};
    }
    for (final e in _entriesIn(s)) {
      final p = points[e.date.substring(0, 7)];
      if (p == null) continue;
      final field = e.kind == 'REVENUE' ? 'revenue_vnd' : 'expense_vnd';
      p[field] = (p[field] as double) + e.amount;
    }
    return points.values.toList();
  }

  Map<String, dynamic> report(LocalScope s) {
    final sum = summary(s);
    final byCategory = <String, ({String name, double amount})>{};
    final byOrchard = <String?, ({double expense, double revenue})>{};
    for (final e in _entriesIn(s)) {
      final o = byOrchard[e.orchardId] ?? (expense: 0, revenue: 0);
      byOrchard[e.orchardId] = e.kind == 'REVENUE'
          ? (expense: o.expense, revenue: o.revenue + e.amount)
          : (expense: o.expense + e.amount, revenue: o.revenue);
      if (e.kind != 'EXPENSE') continue;
      final cat = e.category == 'MATERIAL'
          ? _d.categories.where((c) => c.id == _products[e.productId]?.categoryId).firstOrNull
          : null;
      final key = cat == null ? e.category : 'MATERIAL:${cat.code ?? cat.id}';
      final cur = byCategory[key];
      byCategory[key] = (name: cat?.name ?? financeCategoryName(e.category), amount: (cur?.amount ?? 0) + e.amount);
    }
    var cats = [
      for (final e in byCategory.entries)
        if (e.value.amount > 0) (key: e.key, name: e.value.name, amount: e.value.amount),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    if (cats.length > 5) {
      cats = [
        ...cats.take(4),
        (key: 'REST', name: 'Khác', amount: cats.skip(4).fold<double>(0, (s, c) => s + c.amount)),
      ];
    }
    final expense = sum['expense_vnd'] as double;
    final orchardIds = byOrchard.keys.toList()
      ..sort((a, b) => a == null ? 1 : (b == null ? -1 : (orchardNames[a] ?? '').compareTo(orchardNames[b] ?? '')));
    return {
      ...sum,
      'by_category': [
        for (final c in cats)
          {
            'key': c.key,
            'name': c.name,
            'amount_vnd': c.amount,
            'percent': expense > 0 ? (c.amount * 1000 / expense).round() / 10 : 0,
          },
      ],
      'by_orchard': [
        if (s.orchardId == null)
          for (final id in orchardIds)
            {
              'orchard_id': id,
              'name': id == null ? 'Chi phí chung chưa phân bổ' : orchardNames[id] ?? '',
              'expense_vnd': byOrchard[id]!.expense,
              'revenue_vnd': byOrchard[id]!.revenue,
            },
      ],
      'monthly': monthly(s),
    };
  }

  Map<String, dynamic> dashboard({String? orchardId, String chart = '6m'}) {
    final s = scope('season', orchardId: orchardId);
    return {
      'summary': summary(s),
      'monthly': monthly(chart == 'season' ? s : scope('last6m', orchardId: orchardId)),
      'recent': recent(orchardId),
      'draft_count': draftCount(orchardId),
      'harvest_kg': _d.ledger
          .where((r) => r.kind == LedgerKind.harvest && r.status == 'CONFIRMED' && _inScope(s, r.orchardId, r.occurredOn))
          .fold<double>(0, (sum, r) => sum + money(r.quantity)),
    };
  }

  /// 8 dòng mới nhất: hoạt động, phiếu bán, khoản thu/chi đã xác nhận.
  List<Map<String, dynamic>> recent(String? orchardId) {
    final costs = activityCosts(orchardId: orchardId);
    final items = [
      for (final a in _d.activities)
        if (a.status == 'CONFIRMED' && (orchardId == null || a.orchardIds.contains('"$orchardId"')))
          (
            at: a.localUpdatedAt,
            json: <String, dynamic>{
              'type': 'activity',
              'id': a.id,
              'code': a.typeCode,
              'title': a.typeName,
              'orchards': a.orchardNames,
              'date': a.performedOn,
              'direction': 'OUT',
              'amount_vnd': costs[a.id],
            },
          ),
      for (final r in _d.ledger)
        if (r.status == 'CONFIRMED' && r.kind != LedgerKind.harvest && (orchardId == null || r.orchardId == orchardId))
          (
            at: r.localUpdatedAt,
            json: <String, dynamic>{
              'type': r.kind == LedgerKind.sale ? 'sale' : 'transaction',
              'id': r.id,
              'code': null,
              'title': r.title,
              'orchards': r.subtitle.isEmpty ? null : r.subtitle,
              'date': r.occurredOn,
              'direction': r.direction,
              'amount_vnd': money(r.amount),
            },
          ),
    ]..sort((a, b) {
        final byDate = (b.json['date'] as String).compareTo(a.json['date'] as String);
        return byDate != 0 ? byDate : b.at.compareTo(a.at);
      });
    return [for (final i in items.take(8)) i.json];
  }

  /// Lợi nhuận mùa vụ hiện tại của từng vườn (thẻ vườn).
  List<Map<String, dynamic>> orchardProfits(LocalScope s) => [
    for (final o in _activeOrchards)
      {
        'orchard_id': o.id,
        'profit_vnd': _entriesIn(s)
            .where((e) => e.orchardId == o.id)
            .fold<double>(0, (sum, e) => sum + (e.kind == 'REVENUE' ? e.amount : -e.amount)),
      },
  ];

  /// Thẻ kho một vật tư, mới nhất trước.
  List<Map<String, dynamic>> movements(String productId) {
    final items = moves.where((m) => m.productId == productId).toList().reversed.toList();
    // Sắp xếp ổn định theo ngày giảm dần.
    final order = {for (final (i, m) in items.indexed) m: i};
    items.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : order[a]!.compareTo(order[b]!);
    });
    return [
      for (final m in items)
        {
          'type': m.type,
          'base_quantity': m.quantity,
          'occurred_on': m.date,
          'orchard_name': m.orchardId == null ? null : orchardNames[m.orchardId],
          'lot_code': m.lotCode,
          'reason': m.reason,
        },
    ];
  }

  List<Map<String, dynamic>> purchases() => [
    for (final p in _d.purchases.reversed)
      {
        ...p.body,
        'status': p.body['confirm'] == true ? 'CONFIRMED' : 'DRAFT',
        'total_vnd': _list(p.body['items']).fold<double>(0, (s, l) => s + purchaseLineAmount(l)),
        'items': [
          for (final l in _list(p.body['items']))
            {
              ...l,
              'product_name': productName(l['product_id'] as String),
              'unit_code': unitCode(l['unit_id'] as String),
              'amount_vnd': purchaseLineAmount(l),
            },
        ],
      },
  ]..sort((a, b) => (b['purchased_on'] as String).compareTo(a['purchased_on'] as String));

  static double purchaseLineAmount(Map<String, dynamic> l) => (money(l['quantity']) * money(l['unit_price'])).roundToDouble();

  static List<Map<String, dynamic>> _list(Object? v) => (v as List? ?? const []).cast<Map<String, dynamic>>();

  static double _round4(double v) => (v * 1e4).roundToDouble() / 1e4;

  /// Chia [amount] theo trọng số, làm tròn từng phần tới 1/[precision]; phần dư dồn vào phần cuối có trọng số
  /// để tổng luôn đúng.
  static List<double> _split(double amount, List<double> weights, double precision) {
    final total = weights.fold<double>(0, (s, w) => s + w);
    final last = weights.lastIndexWhere((w) => w > 0);
    var rest = amount;
    final out = List<double>.filled(weights.length, 0);
    for (var i = 0; i < weights.length; i++) {
      if (i == last) {
        out[i] = (rest * math.max(precision, 1)).roundToDouble() / math.max(precision, 1);
        break;
      }
      if (weights[i] <= 0) continue;
      out[i] = (amount * weights[i] / total * precision).roundToDouble() / precision;
      rest -= out[i];
    }
    return out;
  }
}

typedef _Data = ({
  List<db.Orchard> orchards,
  List<db.OrchardBlock> blocks,
  List<db.CropCycle> cycles,
  List<db.Activity> activities,
  List<db.LedgerRecord> ledger,
  List<db.Product> products,
  List<db.CatalogItem> categories,
  List<db.Unit> units,
  List<SyncOutboxPurchase> purchases,
  List<Map<String, dynamic>> counts,
});
