import 'package:agrifarm/features/activity/domain/activity.dart';
import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const units = [
    UnitInfo(id: 'u-g', code: 'g', name: 'gam', dimension: 'MASS'),
    UnitInfo(id: 'u-kg', code: 'kg', name: 'kg', dimension: 'MASS'),
    UnitInfo(id: 'u-ml', code: 'ml', name: 'ml', dimension: 'VOLUME'),
    UnitInfo(id: 'u-bao', code: 'bao', name: 'bao', dimension: 'COUNT'),
  ];

  group('ProductInfo.factorFor', () {
    const fertilizer = ProductInfo(
      id: 'p1',
      name: 'NPK 16-16-8',
      categoryId: 'c1',
      baseUnitId: 'u-kg',
      baseUnitCode: 'kg',
      conversions: [UnitConversion(unitId: 'u-bao', unitCode: 'bao', factorToBase: 50)],
    );

    test('đơn vị gốc = 1, quy đổi riêng theo sản phẩm', () {
      expect(fertilizer.factorFor('u-kg', units), 1);
      expect(fertilizer.factorFor('u-bao', units), 50);
    });

    test('quy đổi chuẩn cùng chiều đo', () {
      expect(fertilizer.factorFor('u-g', units), 0.001);
    });

    test('khác chiều đo thì không quy đổi được', () {
      expect(fertilizer.factorFor('u-ml', units), isNull);
    });
  });

  test('gợi ý đơn vị gốc theo nhóm và dạng thuốc', () {
    expect(suggestBaseUnitCode('PESTICIDE', 'WP'), 'g');
    expect(suggestBaseUnitCode('PESTICIDE', 'ec'), 'ml');
    expect(suggestBaseUnitCode('PESTICIDE', null), 'ml');
    expect(suggestBaseUnitCode('FERTILIZER', null), 'kg');
    expect(suggestBaseUnitCode('TOOL', null), 'cai');
  });

  test('chi phí tạm tính và payload hoạt động', () {
    const draft = ActivityDraft(
      activityTypeId: 't1',
      activityTypeCode: 'FERTILIZE',
      activityTypeName: 'Bón phân',
      performedOn: '2026-12-15',
      orchardIds: ['o1', 'o2'],
      orchardNames: ['Vườn A', 'Vườn B'],
      products: [
        ActivityProductDraft(
          productId: 'p1',
          productName: 'NPK',
          quantity: 1.5,
          unitId: 'u-bao',
          unitCode: 'bao',
          baseQuantity: 75,
          baseUnitCode: 'kg',
          avgCost: 25000,
          stockQty: 100,
          phiDays: 7,
        ),
      ],
      labors: [LaborDraft(workdays: 2, rateVnd: 300000)],
    );

    expect(draft.products.single.provisionalCost, 1875000);
    expect(draft.products.single.stockAfter, 25);
    expect(draft.provisionalCost, 2475000);
    expect(draft.phiDays, 7);

    final json = draft.toJson('a1', confirm: true);
    expect(json['targets'], [
      {'orchard_id': 'o1'},
      {'orchard_id': 'o2'},
    ]);
    expect((json['products'] as List).single['quantity'], '1.5');
    expect((json['labors'] as List).single['workdays'], '2');
    expect(json['confirm'], true);
  });
}
