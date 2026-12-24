import 'package:agrifarm/core/sync/sync_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/crop_cycle/domain/crop_cycle.dart';
import 'package:agrifarm/features/dashboard/data/dashboard_scope.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/iot/data/irrigation_repository.dart';
import 'package:agrifarm/features/iot/domain/irrigation.dart';
import 'package:agrifarm/features/orchard/data/orchard_repository.dart';
import 'package:agrifarm/features/orchard/domain/orchard.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_status_actions.dart';
import 'package:agrifarm/features/shared_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const orchard = Orchard(
  id: 'o1', farmId: 'f1', name: 'Vườn A', status: 'ACTIVE', //
  displayStatus: OrchardDisplayStatus.active, syncState: SyncState.synced,
);

class _Repo extends Fake implements OrchardRepository {
  final calls = <String>[];
  @override
  Future<void> setStatus(Orchard o, String status) async => calls.add(status);
}

class _Scope extends DashboardScope {
  @override
  String? build() => 'o1';
  @override
  void set(String? orchardId) => state = orchardId;
}

ZoneList zones({required bool auto}) => ZoneList.fromJson({
  'items': [
    {
      'id': 'z1', 'name': 'Vùng 1', 'orchard_id': 'o1', 'orchard_name': 'Vườn A', 'pump_id': 'p1', 'pump_name': 'Bơm', //
      'device_id': 'd1', 'device_name': 'Tủ', 'valve_channel': 'valve1', 'max_run_sec': 900, 'daily_max_sec': 2700,
      'daily_max_starts': 3, 'device_online': true,
      'rule': {'id': 'r1', 'state': 'ACTIVE', 'enabled': auto},
    },
  ],
});

void main() {
  Future<(_Repo, ProviderContainer)> open(WidgetTester tester, {bool auto = false, bool cycle = false, String role = 'OWNER'}) async {
    final repo = _Repo();
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'T', role: role)),
        orchardRepositoryProvider.overrideWithValue(repo),
        dashboardScopeProvider.overrideWith(_Scope.new),
        zonesProvider.overrideWith((ref) async => Cached(zones(auto: auto), DateTime(2026))),
        openCyclesProvider.overrideWith((ref) => Stream.value({
              if (cycle)
                'o1': const CropCycleInfo(id: 'c1', orchardId: 'o1', name: 'Vụ 2026', startDate: '2026-01-01', status: 'OPEN'),
            })),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            c = ProviderScope.containerOf(context);
            return TextButton(onPressed: () => archiveOrchard(context, ref, orchard), child: const Text('mở'));
          }),
        ),
      ),
    ));
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    return (repo, c);
  }

  testWidgets('lưu trữ: nhắc vụ đang mở và tưới tự động còn chạy', (tester) async {
    final (repo, c) = await open(tester, auto: true, cycle: true);
    expect(find.textContaining('Vụ 2026 đang mở'), findsOneWidget);
    expect(find.textContaining('Tưới tự động của vườn này vẫn chạy'), findsOneWidget);
    expect(find.textContaining('Chi phí chung'), findsOneWidget);
    await tester.tap(find.text('Lưu trữ'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['ARCHIVED']);
    expect(c.read(dashboardScopeProvider), isNull, reason: 'Tổng quan không còn đứng ở vườn đã lưu trữ');
    expect(find.text('Đã lưu trữ Vườn A'), findsOneWidget);
  });

  testWidgets('không có gì đang chạy thì không nhắc; Hủy thì không đổi', (tester) async {
    final (repo, _) = await open(tester);
    expect(find.textContaining('đang mở'), findsNothing);
    expect(find.textContaining('Tưới tự động'), findsNothing);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);
  });
}
