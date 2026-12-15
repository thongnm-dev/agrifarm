import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/auth/domain/auth_state.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/auth/presentation/login_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuth extends AuthController {
  @override
  Future<AuthState> build() async => const SignedOut();
}

void main() {
  testWidgets('màn đăng nhập kiểm tra trường bắt buộc', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authControllerProvider.overrideWith(_FakeAuth.new)],
      child: MaterialApp(theme: buildTheme(), home: const LoginScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('AgriFarm'), findsOneWidget);
    await tester.tap(find.text('ĐĂNG NHẬP'));
    await tester.pump();
    expect(find.text('Vui lòng nhập số điện thoại'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
  });
}
