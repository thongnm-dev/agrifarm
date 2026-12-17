import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/features/assistant/presentation/assistant_providers.dart';
import 'package:agrifarm/features/assistant/presentation/assistant_screen.dart';
import 'package:agrifarm/features/auth/presentation/auth_controller.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/orchard/presentation/orchard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeApi implements AssistantApi {
  _FakeApi({this.enabled = true, this.provider = 'anthropic', List<Map<String, dynamic>>? providers})
      : providers = providers ??
            [
              {'id': 'anthropic', 'name': 'Anthropic (Claude)', 'model': 'claude-opus-5-5'},
              {'id': 'gemini', 'name': 'Google (Gemini)', 'model': 'gemini-4-argon'},
            ];
  bool enabled;
  String provider;
  final List<Map<String, dynamic>> providers;
  final asked = <String>[];

  @override
  Future<Map<String, dynamic>> status() async =>
      {
        'available': true,
        'enabled': enabled,
        'provider': provider,
        'providers': providers,
        'daily_limit': 20,
        'used_today': asked.length,
      };

  @override
  Future<List<Map<String, dynamic>>> checks(String? orchardId) async => [
    {
      'code': 'STALE_DRAFTS',
      'severity': 'HIGH',
      'title': 'Bản nháp lâu chưa xác nhận',
      'detail': '7 bản ghi ở trạng thái nháp quá 7 ngày.',
      'action': 'Xác nhận hoặc hủy các bản nháp.',
      'count': 7,
      'items': ['Khoản thu/chi ngày 05/01/2026'],
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> history() async => [];

  @override
  Future<Map<String, dynamic>> setEnabled(bool v, {String? provider}) async {
    enabled = v;
    if (provider != null) this.provider = provider;
    return status();
  }

  @override
  Future<Map<String, dynamic>> ask(String question, String? orchardId) async {
    asked.add(question);
    return {'id': 'c1', 'question': question, 'answer': '**Chi phí** tăng do điện.'};
  }
}

void main() {
  testWidgets('kiểm tra dữ liệu và hỏi trợ lý AI', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _FakeApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
          orchardsProvider.overrideWith((ref) => Stream.value(const [])),
          assistantApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp(theme: buildTheme(), home: const AssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bản nháp lâu chưa xác nhận'), findsOneWidget);
    expect(find.text('… và 6 mục khác'), findsOneWidget);
    expect(find.text('Còn 20 lượt hỏi hôm nay. AI có thể nhầm; hãy đối chiếu với báo cáo.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Chi phí ra sao?');
    await tester.tap(find.text('Hỏi'));
    await tester.pumpAndSettle();
    expect(api.asked, ['Chi phí ra sao?']);
    expect(find.text('Chi phí tăng do điện.'), findsOneWidget);

    await tester.tap(find.text('Rà soát tổng quát').first);
    await tester.pumpAndSettle();
    expect(api.asked.last, '');

    // Đổi sang Gemini: hỏi đồng ý lại, đồng ý thì lưu nhà cung cấp mới.
    await tester.tap(find.text('Anthropic (Claude) · claude-opus-5-5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google (Gemini) · gemini-4-argon').last);
    await tester.pumpAndSettle();
    expect(find.text('Dùng Google (Gemini)?'), findsOneWidget);
    await tester.tap(find.text('Đồng ý và bật'));
    await tester.pumpAndSettle();
    expect(api.provider, 'gemini');
  });

  testWidgets('gói Gemini miễn phí: cảnh báo dữ liệu khi xin đồng ý', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _FakeApi(enabled: false, provider: 'gemini_free', providers: [
      {'id': 'gemini_free', 'name': 'Google Gemini (gói miễn phí)', 'model': 'gemini-3.5-flash', 'free_tier': true},
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentFarmProvider.overrideWithValue(Farm(id: 'f1', name: 'Trang trại', role: 'OWNER')),
          orchardsProvider.overrideWith((ref) => Stream.value(const [])),
          assistantApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp(theme: buildTheme(), home: const AssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Đang dùng gói miễn phí'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Dùng Google Gemini (gói miễn phí)?'), findsOneWidget);
    expect(find.textContaining('Google được dùng dữ liệu gửi lên để cải thiện sản phẩm của Google'), findsOneWidget);
    await tester.tap(find.text('Đồng ý và bật'));
    await tester.pumpAndSettle();
    expect(api.enabled, isTrue);
    expect(api.provider, 'gemini_free');
  });

  test('bỏ dấu markdown khỏi câu trả lời', () {
    expect(plainAnswer('## Tóm tắt\n**Chi** phí'), 'Tóm tắt\nChi phí');
  });
}
