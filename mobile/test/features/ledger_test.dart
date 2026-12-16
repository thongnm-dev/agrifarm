import 'dart:convert';

import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' show AppDatabase;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/data/finance_repository.dart';
import 'package:agrifarm/features/inventory/data/purchase_repository.dart';
import 'package:agrifarm/features/ledger/presentation/ledger_screens.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('nhà cung cấp và mua chịu trên máy', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<List<Map<String, dynamic>>> outbox() async => [
      for (final o in await db.select(db.syncOutbox).get()) jsonDecode(o.payload) as Map<String, dynamic>,
    ];

    test('nhà cung cấp mới đẩy trước phiếu nhập mua chịu; mua chịu không có ngày trả tiền', () async {
      final finance = FinanceRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), db);
      final sup = await finance.createSupplier('f1', ' Đại lý Hai Lúa ');
      await PurchaseRepository(db).save(
        farmId: 'f1',
        purchasedOn: '2026-12-01',
        openingBalance: false,
        supplierId: sup['id'] as String,
        supplierName: 'Đại lý Hai Lúa',
        onCredit: true,
        dueOn: '2026-12-31',
        lines: const [
          PurchaseLineDraft(
            productId: 'p1',
            productName: 'NPK',
            quantity: 10,
            unitId: 'bao',
            unitCode: 'bao',
            unitPrice: 1000000,
            baseQuantity: 500,
          ),
        ],
        confirm: true,
      );
      final ops = await outbox();
      expect(ops, hasLength(2));
      expect(ops[0]['path'], '/farms/f1/suppliers');
      expect((ops[0]['body'] as Map)['name'], 'Đại lý Hai Lúa');
      final body = ops[1]['body'] as Map;
      expect(body['supplier_id'], sup['id']);
      expect(body['on_credit'], true);
      expect(body['due_on'], '2026-12-31');
      expect(body['paid_on'], isNull);
    });

    test('mua trả tiền ngay: ngày trả là ngày nhập, không có hạn trả', () async {
      await PurchaseRepository(db).save(
        farmId: 'f1',
        purchasedOn: '2026-12-02',
        openingBalance: false,
        dueOn: '2026-12-31',
        lines: const [
          PurchaseLineDraft(
            productId: 'p1',
            productName: 'NPK',
            quantity: 1,
            unitId: 'bao',
            unitCode: 'bao',
            unitPrice: 1,
            baseQuantity: 50,
          ),
        ],
        confirm: false,
      );
      final body = (await outbox()).single['body'] as Map;
      expect(body['on_credit'], false);
      expect(body['paid_on'], '2026-12-02');
      expect(body['due_on'], isNull);
    });
  });

  group('sổ công nợ', () {
    Widget app(Widget child, {String role = 'OWNER', List<Override> overrides = const []}) => ProviderScope(
      overrides: [currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: role)), ...overrides],
      child: MaterialApp(theme: buildTheme(), home: child),
    );

    final summary = {
      'side': 'payables',
      'outstanding_vnd': '9000000',
      'overdue_vnd': '7000000',
      'items': [
        {
          'party_id': 's1',
          'party_name': 'Đại lý Hai Lúa',
          'outstanding_vnd': '9000000',
          'overdue_vnd': '7000000',
          'open_count': 2,
          'next_due_on': '2026-12-10',
        },
      ],
    };

    testWidgets('phải trả: tổng, quá hạn, đối tác còn nợ', (tester) async {
      await tester.pumpWidget(
        app(
          const LedgerScreen(initialSide: LedgerSide.payables),
          overrides: [
            ledgerSummaryProvider.overrideWith(
              (ref, side) async => side == LedgerSide.payables ? summary : {'outstanding_vnd': '0', 'items': []},
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tổng còn phải trả'), findsOneWidget);
      expect(find.text('Quá hạn: 7.000.000đ'), findsOneWidget);
      expect(find.text('Đại lý Hai Lúa'), findsOneWidget);
      expect(find.text('2 phiếu còn nợ · hạn gần nhất 10/12/2026'), findsOneWidget);
    });

    final detail = {
      'side': 'receivables',
      'party': {'party_id': 'b1', 'party_name': 'Chú Tư', 'outstanding_vnd': '25000000', 'overdue_vnd': '0'},
      'documents': [
        {
          'id': 'x1',
          'date': '2026-12-09',
          'title': 'Bán sầu riêng (bao vườn)',
          'total_vnd': '30000000',
          'paid_vnd': '5000000',
          'outstanding_vnd': '25000000',
          'overdue': false,
        },
        {
          'id': 'x2',
          'date': '2026-12-02',
          'title': 'Bán sầu riêng',
          'total_vnd': '50000000',
          'paid_vnd': '50000000',
          'outstanding_vnd': '0',
          'overdue': false,
        },
      ],
      'payments': [
        {'id': 'p1', 'document_id': 'x2', 'paid_on': '2026-12-16', 'amount_vnd': '40000000'},
      ],
    };

    for (final (role, canPay) in [('OWNER', true), ('VIEWER', false)]) {
      testWidgets('chi tiết phải thu, $role ${canPay ? 'được' : 'không được'} ghi thu tiền', (tester) async {
        await tester.pumpWidget(
          app(
            const PartyLedgerScreen(side: LedgerSide.receivables, partyId: 'b1'),
            role: role,
            overrides: [ledgerDetailProvider.overrideWith((ref, k) async => detail)],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Chú Tư'), findsOneWidget);
        expect(find.text('Còn 25.000.000đ'), findsOneWidget);
        expect(find.text('Đã đủ'), findsOneWidget);
        expect(find.text('Lịch sử thu tiền'), findsOneWidget);
        expect(find.text('Ghi nhận thu tiền'), canPay ? findsOneWidget : findsNothing);
      });
    }
  });
}
