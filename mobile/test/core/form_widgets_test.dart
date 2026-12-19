import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/widgets/form_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

class _Opener extends StatelessWidget {
  const _Opener({required this.dirty});
  final bool dirty;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DiscardGuard(
              dirty: dirty,
              child: Scaffold(
                appBar: AppBar(title: const Text('Form')),
                body: const SizedBox(),
                bottomNavigationBar: FormActionBar(
                  children: [OutlinedButton(onPressed: () {}, child: const Text('Lưu nháp'))],
                ),
              ),
            ),
          ),
        ),
        child: const Text('Mở'),
      ),
    ),
  );
}

void main() {
  testWidgets('form đang nhập dở: bấm quay lại thì hỏi, chọn Nhập tiếp thì ở lại', (t) async {
    await t.pumpWidget(_app(const _Opener(dirty: true)));
    await t.tap(find.text('Mở'));
    await t.pumpAndSettle();
    expect(find.text('Lưu nháp'), findsOneWidget);

    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Bỏ thông tin đang nhập?'), findsOneWidget);
    await t.tap(find.text('Nhập tiếp'));
    await t.pumpAndSettle();
    expect(find.text('Form'), findsOneWidget);

    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.text('Bỏ'));
    await t.pumpAndSettle();
    expect(find.text('Form'), findsNothing);
    expect(find.text('Mở'), findsOneWidget);
  });

  testWidgets('form chưa nhập gì: quay lại ngay, không hỏi', (t) async {
    await t.pumpWidget(_app(const _Opener(dirty: false)));
    await t.tap(find.text('Mở'));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Bỏ thông tin đang nhập?'), findsNothing);
    expect(find.text('Mở'), findsOneWidget);
  });

  testWidgets('chữ cuối dòng danh sách (số tiền) không nhỏ hơn 14sp', (t) async {
    await t.pumpWidget(_app(const Scaffold(
      body: ListTile(title: Text('Phun thuốc'), trailing: Text('-744.000đ')),
    )));
    final style = t.widget<RichText>(find.descendant(of: find.text('-744.000đ'), matching: find.byType(RichText)));
    expect(style.text.style?.fontSize, greaterThanOrEqualTo(14));
  });

  testWidgets('báo đã lưu: nền xanh, có dấu tích, hiện lâu hơn', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSnack(context, 'Đã lưu khoản chi', success: true),
            child: const Text('lưu'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('lưu'));
    await t.pump();
    final bar = t.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.backgroundColor, AppColors.primary);
    expect(bar.duration, const Duration(seconds: 5));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Đã lưu khoản chi'), findsOneWidget);
  });
}
