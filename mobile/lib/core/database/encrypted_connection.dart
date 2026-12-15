import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';

/// Tên file CSDL mã hóa (khác tên cũ `agrifarm` chưa mã hóa).
const encryptedDbName = 'agrifarm_enc';
const _legacyDbName = 'agrifarm';
const dbKeyStorageKey = 'agrifarm_db_key';

/// Sinh khóa ngẫu nhiên 32 byte, dạng hex.
String generateDbKey([Random? random]) {
  final r = random ?? Random.secure();
  return List.generate(32, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Lấy khóa CSDL trong kho bảo mật của máy (Keychain/Keystore), tạo mới nếu chưa có.
Future<String> loadOrCreateDbKey(FlutterSecureStorage storage) async {
  final existing = await storage.read(key: dbKeyStorageKey);
  if (existing != null && existing.length == 64) return existing;
  final key = generateDbKey();
  await storage.write(key: dbKeyStorageKey, value: key);
  return key;
}

/// Đặt khóa cho kết nối SQLite3MultipleCiphers và kiểm tra thư viện có hỗ trợ mã hóa.
///
/// Dart có thể âm thầm dùng SQLite của hệ điều hành (không mã hóa) nếu nạp
/// thư viện lỗi, nên phải kiểm tra `pragma cipher` thay vì tin cấu hình.
void applyDbKey(CommonDatabase db, String hexKey) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hexKey)) {
    throw ArgumentError('Khóa CSDL không hợp lệ');
  }
  final cipher = db.select('pragma cipher');
  if (cipher.isEmpty) {
    throw StateError('Thư viện SQLite không hỗ trợ mã hóa (cần sqlite3mc)');
  }
  db.execute("pragma hexkey = '$hexKey'");
  // Đọc thử để phát hiện sai khóa ngay khi mở.
  db.select('select count(*) from sqlite_master');
}

/// Mở CSDL của app, mã hóa toàn bộ file bằng khóa lưu trong kho bảo mật.
QueryExecutor openEncryptedDatabase({FlutterSecureStorage storage = const FlutterSecureStorage()}) {
  return LazyDatabase(() async {
    final key = await loadOrCreateDbKey(storage);
    await _deleteLegacyPlainDatabase();
    return driftDatabase(
      name: encryptedDbName,
      native: DriftNativeOptions(setup: (db) => applyDbKey(db, key)),
    );
  });
}

/// Bản cài trước PR 4 dùng file chưa mã hóa. App chưa phát hành nên xóa file cũ;
/// dữ liệu sẽ được tải lại từ máy chủ ở lần đồng bộ đầu tiên.
Future<void> _deleteLegacyPlainDatabase() async {
  final dir = await getApplicationDocumentsDirectory();
  for (final suffix in const ['', '-wal', '-shm', '-journal']) {
    final f = File(p.join(dir.path, '$_legacyDbName.sqlite$suffix'));
    if (await f.exists()) await f.delete();
  }
}
