import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Giữ một bộ màu, cỡ chữ, cỡ nút cho cả app: giá trị mới phải khai báo trong `app/theme.dart`.
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('app/theme.dart'));

  List<String> matches(RegExp re, {Set<String> except = const {}}) => [
        for (final f in files)
          if (!except.any(f.path.endsWith))
            for (final (i, line) in f.readAsLinesSync().indexed)
              if (re.hasMatch(line)) '${f.path}:${i + 1}: ${line.trim()}',
      ];

  test('màu lấy từ AppColors', () {
    // Ảnh vườn minh họa vẽ bằng code nên giữ bảng màu riêng.
    expect(matches(RegExp(r'Color\(0x'), except: {'core/widgets/soft_widgets.dart'}), isEmpty);
  });

  test('cỡ chữ lấy từ AppText', () => expect(matches(RegExp(r'fontSize: *\d')), isEmpty));

  test('cỡ nút lấy từ AppButtons', () => expect(matches(RegExp(r'minimumSize: *(const )?Size')), isEmpty));

  test('thông báo ngắn đi qua showSnack', () {
    // Thông báo có nút "Hoàn tác" cần SnackBarAction.
    expect(
      matches(RegExp(r'showSnackBar\('), except: {'core/widgets/form_widgets.dart', 'task/presentation/task_widgets.dart'}),
      isEmpty,
    );
  });
}
