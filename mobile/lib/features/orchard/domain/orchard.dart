import '../../../core/sync/sync_state.dart';

/// Trạng thái hiển thị của vườn. "Chuẩn bị" = đang hoạt động nhưng chưa có mùa vụ mở.
enum OrchardDisplayStatus {
  active('ACTIVE', 'Đang hoạt động'),
  preparing('PREPARING', 'Chuẩn bị'),
  paused('PAUSED', 'Tạm ngưng'),
  archived('ARCHIVED', 'Ngừng');

  const OrchardDisplayStatus(this.code, this.label);
  final String code;
  final String label;

  static OrchardDisplayStatus fromCode(String? code) => values
      .firstWhere((s) => s.code == code, orElse: () => OrchardDisplayStatus.preparing);
}

class Orchard {
  const Orchard({
    required this.id,
    required this.farmId,
    required this.name,
    required this.status,
    required this.displayStatus,
    required this.syncState,
    this.code,
    this.plantingAreaCode,
    this.areaHa,
    this.plantedOn,
    this.address,
    this.notes,
    this.blockCount = 0,
    this.treeCount = 0,
    this.bearingCount = 0,
    this.serverVersion,
  });

  final String id;
  final String farmId;
  final String name;
  final String status;
  final OrchardDisplayStatus displayStatus;
  final SyncState syncState;
  final String? code;
  final String? plantingAreaCode;
  final String? areaHa;
  final String? plantedOn;
  final String? address;
  final String? notes;
  final int blockCount;
  final int treeCount;
  final int bearingCount;
  final int? serverVersion;
}

class OrchardBlock {
  const OrchardBlock({
    required this.id,
    required this.orchardId,
    required this.name,
    required this.syncState,
    this.varietyName,
    this.areaHa,
    this.plantedYear,
    this.treeCount = 0,
    this.bearingCount = 0,
  });

  final String id;
  final String orchardId;
  final String name;
  final SyncState syncState;
  final String? varietyName;
  final String? areaHa;
  final int? plantedYear;
  final int treeCount;
  final int bearingCount;
}

/// Dữ liệu form WF-04 (Thêm/Sửa vườn).
class OrchardDraft {
  const OrchardDraft({
    required this.name,
    this.code,
    this.plantingAreaCode,
    this.areaHa,
    this.plantedOn,
    this.address,
    this.notes,
  });

  final String name;
  final String? code;
  final String? plantingAreaCode;
  final String? areaHa;
  final String? plantedOn;
  final String? address;
  final String? notes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': code,
        'planting_area_code': plantingAreaCode,
        'area_ha': areaHa,
        'planted_on': plantedOn,
        'address': address,
        'notes': notes,
      };
}

/// Dữ liệu form WF-20 (thêm khu vực).
class BlockDraft {
  const BlockDraft({
    required this.name,
    this.areaHa,
    this.plantedYear,
    this.treeCount,
    this.bearingCount,
  });

  final String name;
  final String? areaHa;
  final int? plantedYear;
  final int? treeCount;
  final int? bearingCount;

  Map<String, dynamic> toJson() => {
        'name': name,
        'area_ha': areaHa,
        'planted_year': plantedYear,
        'tree_count': treeCount,
        'bearing_count': bearingCount,
      };
}
