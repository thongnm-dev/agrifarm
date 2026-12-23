import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/database/app_database.dart' hide Farm;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/network/api_exception.dart';
import 'package:agrifarm/core/providers.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/features/auth/domain/auth_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/auth/presentation/change_password_screen.dart';
import 'package:agrifarm/features/auth/presentation/delete_account_screen.dart';
import 'package:agrifarm/features/auth/presentation/forgot_password_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStorage extends TokenStorage {
  StoredSession? session = const StoredSession(accessToken: 'a', refreshToken: 'r', userId: 'u1', fullName: 'Chủ', phone: '+84912345678');
  @override
  Future<StoredSession?> read() async => session;
  @override
  Future<void> write(StoredSession s) async => session = s;
  @override
  Future<void> clear() async => session = null;
}

class _FakeApi extends ApiClient {
  _FakeApi(TokenStorage storage) : super(storage: storage, onSessionExpired: () {});

  final calls = <(String, Object?)>[];
  Map<String, dynamic> preview = {'can_delete': true, 'farms': <dynamic>[]};
  ApiException? error;

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async =>
      path == '/me/deletion' ? preview : {'items': <dynamic>[]};

  @override
  Future<Map<String, dynamic>> post(String path, {Object? body, bool auth = true, String? idempotencyKey}) async {
    calls.add((path, body));
    if (error != null) throw error!;
    if (path == '/auth/password/otp') return {'expires_in': 300, 'resend_after': 60};
    if (path == '/me/deletion') return {};
    return {
      'user': {'id': 'u1', 'full_name': 'Chủ', 'phone': '+84912345678'},
      'tokens': {'access_token': 'a2', 'refresh_token': 'r2'},
    };
  }
}

/// Đổi mật khẩu, quên mật khẩu (OTP) và xóa tài khoản.
void main() {
  late _MemoryStorage storage;
  late _FakeApi api;
  late AppDatabase db;
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1000);
    addTearDown(tester.view.reset);
    storage = _MemoryStorage();
    api = _FakeApi(storage);
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      apiClientProvider.overrideWithValue(api),
      databaseProvider.overrideWithValue(db),
    ]);
    // Như app thật: phiên đã đọc xong trước khi mở màn.
    container.listen(authControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('Trang chủ')), routes: [
        GoRoute(path: 'x', builder: (_, _) => screen),
      ]),
    ], initialLocation: '/x');
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('quên mật khẩu: gửi mã, chờ gửi lại, đặt mật khẩu mới', (tester) async {
    await open(tester, const ForgotPasswordScreen(phone: '0912345678'));
    await tap(tester, find.text('Gửi mã'));
    expect(api.calls.single.$1, '/auth/password/otp');
    expect(api.calls.single.$2, {'phone': '0912345678'});
    expect(find.textContaining('0912 345 678', findRichText: true), findsOneWidget);
    expect(find.textContaining('Gửi lại mã sau'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '12345');
    await tester.enterText(find.byType(TextFormField).at(1), 'ngan');
    await tap(tester, find.text('Đổi mật khẩu và đăng nhập'));
    expect(find.text('Vui lòng nhập đủ 6 số'), findsOneWidget);
    expect(find.text('Mật khẩu cần ít nhất 8 ký tự'), findsOneWidget);
    expect(api.calls, hasLength(1));

    await tester.pump(const Duration(seconds: 61));
    expect(find.text('Gửi lại mã'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '123456');
    await tester.enterText(find.byType(TextFormField).at(1), 'matkhaumoi');
    await tap(tester, find.text('Đổi mật khẩu và đăng nhập'));
    expect(api.calls.last.$1, '/auth/password/reset');
    expect(api.calls.last.$2, {'phone': '0912345678', 'code': '123456', 'new_password': 'matkhaumoi'});
    expect(storage.session!.refreshToken, 'r2');
    expect(find.text('Trang chủ'), findsOneWidget);
    await close(tester);
  });

  testWidgets('đổi mật khẩu: phải khác mật khẩu cũ, lưu phiên mới', (tester) async {
    await open(tester, const ChangePasswordScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'matkhau123');
    await tester.enterText(find.byType(TextFormField).at(1), 'matkhau123');
    await tap(tester, find.text('Lưu'));
    expect(find.text('Mật khẩu mới phải khác mật khẩu hiện tại'), findsOneWidget);
    expect(api.calls, isEmpty);

    await tester.enterText(find.byType(TextFormField).at(1), 'matkhaumoi');
    api.error = const ApiException('NETWORK', 'Không kết nối được máy chủ. Dữ liệu vẫn được lưu trên máy.');
    await tap(tester, find.text('Lưu'));
    expect(find.textContaining('kiểm tra mạng'), findsOneWidget);
    expect(find.textContaining('lưu trên máy'), findsNothing);

    api.error = null;
    await tap(tester, find.text('Lưu'));
    expect(storage.session!.accessToken, 'a2');
    expect(find.text('Trang chủ'), findsOneWidget);
    await close(tester);
  });

  testWidgets('xóa tài khoản: còn người khác trong trang trại thì chưa cho xóa', (tester) async {
    await open(tester, const SizedBox());
    api.preview = {
      'can_delete': false,
      'farms': [
        {'id': 'f1', 'name': 'Trang trại A', 'role': 'OWNER', 'other_members': 2, 'auto_rules': 1},
      ],
    };
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildTheme(), home: const DeleteAccountScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Còn 2 người khác'), findsOneWidget);
    expect(find.textContaining('1 vùng đang bật tưới tự động'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    await close(tester);
  });

  testWidgets('xóa tài khoản: hỏi lại, rồi xóa phiên và dữ liệu trên máy', (tester) async {
    await open(tester, const DeleteAccountScreen());
    await db.into(db.orchards).insert(OrchardsCompanion.insert(id: 'o1', farmId: 'f1', name: 'Vườn A'));
    final button = find.widgetWithText(FilledButton, 'Xóa tài khoản');
    await tap(tester, button);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'matkhau123');
    await tap(tester, button);
    await tap(tester, find.text('Giữ lại'));
    expect(api.calls, isEmpty);

    await tap(tester, button);
    await tap(tester, find.text('Xóa vĩnh viễn'));
    expect(api.calls.single.$1, '/me/deletion');
    expect(api.calls.single.$2, {'password': 'matkhau123'});
    expect(storage.session, isNull);
    expect(await db.select(db.orchards).get(), isEmpty);
    expect(container.read(authControllerProvider).value, isA<SignedOut>());
    await close(tester);
  });
}
