import 'package:agrifarm/app/theme.dart';
import 'package:agrifarm/core/widgets/one_line_label.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Số dòng thực tế của một nhãn đã render.
int _lines(WidgetTester t, String text) {
  final p = t.renderObject<RenderParagraph>(find.text(text));
  final single = TextPainter(text: p.text, textDirection: TextDirection.ltr, textScaler: p.textScaler)..layout();
  return (p.size.height / single.height).round();
}

void main() {
  testWidgets('nhãn nút dài không xuống dòng trên màn hẹp', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const long = 'Một nhãn nút rất dài bằng tiếng Việt';
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('$long 1'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: () {}, child: const Text('$long 2'))),
            ]),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('$long 3'))),
            ]),
            SizedBox(
              width: 200,
              child: TextButton(onPressed: () {}, child: const Text('$long 4')),
            ),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: OneLineLabel('$long 5')),
                ButtonSegment(value: 1, label: OneLineLabel('$long 6')),
              ],
              selected: const {0},
              onSelectionChanged: (_) {},
            ),
          ]),
        ),
      ),
    ));
    expect(t.takeException(), isNull);
    for (var i = 1; i <= 6; i++) {
      expect(_lines(t, '$long $i'), 1, reason: 'nhãn $i bị xuống dòng');
    }
  });
}
