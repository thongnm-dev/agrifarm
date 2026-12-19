import 'package:agrifarm/core/database/app_database.dart' hide Farm;
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/crop_cycle/domain/crop_cycle.dart';
import 'package:agrifarm/features/crop_cycle/presentation/crop_cycle_card.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lỗi vòng rà soát 4: mở "Chuyển giai đoạn" lần đầu thì ô Giai đoạn mới trống (đọc danh mục
/// bằng ref.read khi chưa ai theo dõi), bấm Lưu không làm gì.
void main() {
  testWidgets('hộp Chuyển giai đoạn có danh sách giai đoạn ngay lần mở đầu', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      for (final (i, (code, name)) in [('POST_HARVEST', 'Sau thu hoạch'), ('FLOWERING', 'Ra hoa')].indexed) {
        await db.into(db.catalogItems).insert(
              CatalogItemsCompanion.insert(id: 'g$i', farmId: 'f1', kind: 'growth_stage', code: Value(code), name: name),
            );
      }
    });
    const cycle = CropCycleInfo(
      id: 'c1',
      orchardId: 'o1',
      name: 'Vụ 2026',
      startDate: '2026-01-05',
      status: 'OPEN',
      currentStageCode: 'POST_HARVEST',
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        currentFarmProvider.overrideWithValue(const Farm(id: 'f1', name: 'T', role: 'OWNER')),
      ],
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => showChangeStageDialog(context, ref, cycle),
            child: const Text('mở'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('mở'));
    // Đọc danh mục từ CSDL là bất đồng bộ thật: cho nó chạy rồi mới vẽ khung.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Chuyển giai đoạn'), findsOneWidget);
    // Gợi ý sẵn giai đoạn kế tiếp sau giai đoạn hiện tại.
    expect(find.text('Ra hoa'), findsOneWidget);

    // Gỡ cây widget để provider và truy vấn theo dõi được hủy trước khi test kết thúc.
    await tester.pumpWidget(const SizedBox());
    // Drift dọn bộ hẹn giờ của truy vấn theo dõi sau khi gỡ cây widget.
    await tester.pump(const Duration(seconds: 1));
  });
}
