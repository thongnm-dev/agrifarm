import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/network/api_client.dart';
import '../domain/farm.dart';

class FarmRepository {
  FarmRepository(this._api, this._db);

  final ApiClient _api;
  final db.AppDatabase _db;

  /// Lấy trang trại từ server và lưu xuống máy; trả về bản trên máy nếu offline.
  Future<Farm?> loadPrimaryFarm() async {
    try {
      final res = await _api.get('/farms');
      final items = (res['items'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(Farm.fromJson)
          .toList();
      await _db.transaction(() async {
        await _db.delete(_db.farms).go();
        for (final f in items) {
          await _saveLocal(f);
        }
      });
      return items.isEmpty ? null : items.first;
    } catch (_) {
      return localPrimaryFarm();
    }
  }

  Future<Farm?> localPrimaryFarm() async {
    final row = await (_db.select(_db.farms)..limit(1)).getSingleOrNull();
    if (row == null) return null;
    return Farm(id: row.id, name: row.name, role: row.role, version: row.serverVersion);
  }

  /// Tạo trang trại (onboarding). Cần online vì server sinh danh mục mặc định.
  Future<Farm> create(String name) async {
    final res = await _api.post('/farms', body: {
      'id': const Uuid().v4(),
      'name': name.trim(),
    });
    final f = Farm.fromJson(res);
    await _saveLocal(f);
    return f;
  }

  Future<void> _saveLocal(Farm f) => _db.into(_db.farms).insertOnConflictUpdate(
        db.FarmsCompanion.insert(
          id: f.id,
          name: f.name,
          role: f.role,
          serverVersion: Value(f.version),
        ),
      );
}
