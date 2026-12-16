import 'dart:convert';

import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' show AppDatabase;
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/inventory/data/inventory_repository.dart';
import 'package:agrifarm/features/inventory/data/purchase_repository.dart';
import 'package:agrifarm/features/inventory/presentation/order_screens.dart';
import 'package:agrifarm/features/inventory/presentation/warehouse_screens.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('phiếu nhập gửi kho và lô/hạn dùng từng dòng', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await PurchaseRepository(db).save(
      farmId: 'f1',
      purchasedOn: '2026-12-01',
      openingBalance: false,
      warehouseId: 'wh-a',
      lines: const [
        PurchaseLineDraft(
          productId: 'p1',
          productName: 'NPK',
          quantity: 2,
          unitId: 'bao',
          unitCode: 'bao',
          unitPrice: 1000000,
          baseQuantity: 100,
          lotCode: 'L1',
          expiresOn: '2027-06-30',
        ),
      ],
      confirm: true,
    );
    final op = jsonDecode((await db.select(db.syncOutbox).get()).single.payload) as Map;
    final body = op['body'] as Map;
    expect(body['warehouse_id'], 'wh-a');
    final item = (body['items'] as List).single as Map;
    expect(item['lot_code'], 'L1');
    expect(item['expires_on'], '2027-06-30');
  });

  test('nhãn hạn dùng và trạng thái đơn', () {
    expect(expiryLabel(15), 'Còn 15 ngày');
    expect(expiryLabel(0), 'Hết hạn hôm nay');
    expect(expiryLabel(-3), 'Đã hết hạn 3 ngày');
    expect(expiryLabel(null), 'Không có hạn dùng');
    expect(isExpiringSoon(30), isTrue);
    expect(isExpiringSoon(31), isFalse);
    expect(orderStatusLabel('PARTIAL'), 'Nhận một phần');
  });

  Widget app(Widget child, {String role = 'OWNER', List<Override> overrides = const []}) => ProviderScope(
    overrides: [currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: role)), ...overrides],
    child: MaterialApp(theme: buildTheme(), home: child),
  );

  testWidgets('lô sắp hết hạn: tên, kho, số còn lại', (tester) async {
    await tester.pumpWidget(
      app(
        const LotsScreen(expiringOnly: true),
        overrides: [
          lotsProvider.overrideWith(
            (ref, k) async => [
              {
                'lot_id': 'l1',
                'product_name': 'NPK',
                'warehouse_name': 'Kho chung',
                'lot_code': 'L1',
                'expires_on': '2026-12-31',
                'quantity': '500',
                'base_unit_code': 'kg',
                'days_left': 15,
              },
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NPK'), findsOneWidget);
    expect(find.text('Lô L1 · HSD 31/12/2026 · Kho chung'), findsOneWidget);
    expect(find.text('500 kg'), findsOneWidget);
    expect(find.text('Còn 15 ngày'), findsOneWidget);
  });

  final order = {
    'id': 'o1',
    'supplier_name': 'Đại lý Hai Lúa',
    'ordered_on': '2026-12-08',
    'expected_on': '2026-12-12',
    'status': 'PARTIAL',
    'overdue': true,
    'total_vnd': '19000000',
    'items': [
      {
        'id': 'i1',
        'product_name': 'NPK',
        'quantity': '20',
        'unit_code': 'bao',
        'unit_price': '950000',
        'amount_vnd': '19000000',
        'remaining_quantity': '5',
      },
    ],
  };

  for (final (role, canReceive) in [('OWNER', true), ('VIEWER', false)]) {
    testWidgets('đơn nhận một phần, $role ${canReceive ? 'được' : 'không được'} nhận hàng', (tester) async {
      await tester.pumpWidget(
        app(
          const PurchaseOrderDetailScreen(orderId: 'o1'),
          role: role,
          overrides: [orderProvider.overrideWith((ref, id) async => order)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nhận một phần'), findsOneWidget);
      expect(find.text('Quá ngày dự kiến'), findsOneWidget);
      expect(find.textContaining('còn 5'), findsOneWidget);
      expect(find.text('Nhận hàng'), canReceive ? findsOneWidget : findsNothing);
      expect(find.text('Hủy đơn'), findsNothing); // đã nhận một phần thì không hủy
    });
  }
}
