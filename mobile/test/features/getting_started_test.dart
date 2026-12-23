import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/dashboard/presentation/getting_started_card.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:agrifarm/features/sync/presentation/outbox_describe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('thẻ Bắt đầu', () {
    Orchard orchard(String id, int trees) => Orchard(
          id: id,
          farmId: 'f',
          name: 'Vườn $id',
          status: 'ACTIVE',
          displayStatus: OrchardDisplayStatus.values.first,
          syncState: SyncState.synced,
          treeCount: trees,
        );

    test('trang trại mới: chưa xong bước nào, vườn chưa có số cây dẫn tới form sửa vườn đó', () {
      final steps = gettingStartedSteps(orchards: [orchard('o1', 0)], hasStock: false, hasTask: false, hasActivity: false);
      expect(steps.map((s) => s.done), [false, false, false, false]);
      expect(steps.first.route, '/orchards/o1/edit');
    });

    test('đánh dấu xong theo dữ liệu', () {
      final steps = gettingStartedSteps(orchards: [orchard('o1', 120)], hasStock: true, hasTask: true, hasActivity: false);
      expect(steps.map((s) => s.done), [true, true, true, false]);
    });
  });

  group('mô tả hàng đợi đồng bộ', () {
    const names = {'o1': 'Vườn Ri6 nhà'};
    test('thu hoạch: tổng kg, vườn, ngày', () {
      final d = describeOutboxOp(
        entityType: 'harvest',
        operation: 'CREATE',
        path: '/farms/f/harvests',
        body: {
          'orchard_id': 'o1',
          'harvested_on': '2026-12-19',
          'items': [
            {'weight_kg': '1200'},
            {'weight_kg': '400.5'},
          ],
        },
        orchardNames: names,
      );
      expect(d.title, 'Thu hoạch: 1.600,5 kg');
      expect(d.detail, 'Vườn Ri6 nhà · 19/12/2026');
    });

    test('khoản chi và thao tác đánh dấu xong việc', () {
      final d = describeOutboxOp(
        entityType: 'finance_txn',
        operation: 'CREATE',
        path: '/farms/f/finance/transactions',
        body: {'kind': 'EXPENSE', 'amount_vnd': '300000', 'description': 'Tiền điện', 'occurred_on': '2026-12-19'},
        orchardNames: names,
      );
      expect(d.title, 'Khoản thu/chi: Chi 300.000đ');
      expect(d.detail, 'Tiền điện · 19/12/2026');

      final a = describeOutboxOp(
        entityType: 'task',
        operation: 'ACTION',
        path: '/farms/f/tasks/t1/complete',
        body: const {},
        orchardNames: names,
      );
      expect(a.title, 'Việc: đánh dấu xong');
    });
  });
}
