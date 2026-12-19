import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' show CachedResponsesCompanion;
import '../../../core/providers.dart';

/// Khóa lưu "Chế độ đơn giản" trên máy (bảng cached_responses, như nút Ẩn của thẻ Bắt đầu).
/// Là tùy chọn của từng máy: chủ vườn có thể bật cho điện thoại của cha mẹ hay người làm.
const simpleModeKey = 'ui:simple_mode';

/// Chế độ đơn giản dành cho người ít rành điện thoại: chỉ giữ việc cần làm, nhật ký vườn, tưới
/// và nút "+ Ghi nhận"; ẩn tab Thu chi, báo cáo, biểu đồ, kho; chữ to hơn.
/// Chỉ đổi giao diện, không đổi quyền: các màn bị ẩn vẫn mở được nếu có đường dẫn.
final simpleModeProvider = StreamProvider<bool>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.cachedResponses)..where((t) => t.key.equals(simpleModeKey)))
      .watchSingleOrNull()
      .map((r) => r?.body == '1');
});

Future<void> setSimpleMode(WidgetRef ref, bool on) {
  final db = ref.read(databaseProvider);
  return db.into(db.cachedResponses).insertOnConflictUpdate(
    CachedResponsesCompanion.insert(key: simpleModeKey, body: on ? '1' : '0', fetchedAt: DateTime.now()),
  );
}

/// Chữ phóng thêm khi bật chế độ đơn giản (nhân với cỡ chữ hệ thống).
const simpleModeTextBoost = 1.15;
