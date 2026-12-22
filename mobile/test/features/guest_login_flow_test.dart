import 'package:agrifarm/app/app.dart';
import 'package:agrifarm/core/database/app_database.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStorage extends TokenStorage {
  StoredSession? session;
  @override
  Future<StoredSession?> read() async => session;
  @override
  Future<void> write(StoredSession s) async => session = s;
  @override
  Future<void> clear() async => session = null;
}

void main() {
  testWidgets('Dùng không cần đăng nhập: từ màn đăng nhập vào thẳng app, không cần mạng', (tester) async {
    await initializeDateFormatting('vi');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1200);
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStorageProvider.overrideWithValue(_MemoryStorage()),
        ],
        child: const AgriFarmApp(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.text('Dùng không cần đăng nhập'));
    await settle();
    // Lỗi cũ: đã vào chế độ không đăng nhập nhưng vẫn đứng ở màn đăng nhập.
    expect(find.text('Trang trại của bạn'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Vườn nhà');
    await tester.tap(find.text('Tiếp tục'));
    await settle();
    await tester.tap(find.text('Tiếp tục'));
    await settle();
    // Lỗi cũ: danh sách giai đoạn trống vì app chưa có trang trại hiện tại.
    await tester.tap(find.text('Giai đoạn hiện tại'));
    await settle();
    expect(find.byType(DropdownMenuItem<String>), findsWidgets);
    await tester.tap(find.text('Ra hoa').last);
    await settle();
    await tester.tap(find.text('Hoàn tất'));
    await settle();
    expect(find.textContaining('Vườn nhà'), findsWidgets);
    expect(find.text('Ghi nhận'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
