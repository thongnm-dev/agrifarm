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
        // Giữ trang trại tạo lúc chưa đăng nhập mà chưa kịp đưa lên tài khoản.
        await (_db.delete(_db.farms)..where((t) => t.serverVersion.isNotNull())).go();
        for (final f in items) {
          await _saveLocal(f);
        }
      });
      return await localPrimaryFarm(fallback: items.firstOrNull);
    } catch (_) {
      return localPrimaryFarm();
    }
  }

  static const _preferredKey = 'preferred_farm';

  Future<String?> preferredFarmId() async {
    final row = await (_db.select(_db.cachedResponses)..where((t) => t.key.equals(_preferredKey))).getSingleOrNull();
    return row?.body;
  }

  /// Ghi nhớ trang trại đang dùng khi người dùng thuộc nhiều trang trại.
  Future<void> setPreferredFarm(String farmId) => _db.into(_db.cachedResponses).insertOnConflictUpdate(
        db.CachedResponsesCompanion.insert(key: _preferredKey, body: farmId, fetchedAt: DateTime.now()),
      );

  Future<List<Farm>> localFarms() async {
    final rows = await (_db.select(_db.farms)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    return [for (final r in rows) Farm(id: r.id, name: r.name, role: r.role, version: r.serverVersion)];
  }

  /// Trang trại chọn gần nhất; chưa chọn thì [fallback], rồi tới trang trại đầu tiên trên máy.
  Future<Farm?> localPrimaryFarm({Farm? fallback}) async {
    final farms = await localFarms();
    final preferred = await preferredFarmId();
    return farms.where((f) => f.id == preferred).firstOrNull ?? fallback ?? farms.firstOrNull;
  }

  /// Lưu trang trại vừa tham gia qua lời mời.
  Future<void> saveJoined(Farm f) async {
    await _saveLocal(f);
    await setPreferredFarm(f.id);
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
