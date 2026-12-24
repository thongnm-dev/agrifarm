import '../../../core/sync/sync_state.dart';

/// Trạng thái hiển thị của vườn. "Chuẩn bị" = đang hoạt động nhưng chưa có mùa vụ mở.
enum OrchardDisplayStatus {
  active('ACTIVE', 'Đang hoạt động'),
  preparing('PREPARING', 'Chuẩn bị'),
  paused('PAUSED', 'Tạm ngưng'),
  archived('ARCHIVED', 'Đã lưu trữ');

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
    this.latitude,
    this.longitude,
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
  final String? latitude;
  final String? longitude;
  final String? notes;
  final int blockCount;
  final int treeCount;
  final int bearingCount;
  final int? serverVersion;

  bool get archived => status == 'ARCHIVED';
  bool get paused => status == 'PAUSED';

  bool get hasLocation => latitude != null && longitude != null;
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
    this.serverVersion,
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
  final int? serverVersion;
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
    this.latitude,
    this.longitude,
    this.notes,
  });

  /// Bản nháp từ vườn đang có, dùng cho form sửa.
  factory OrchardDraft.fromOrchard(Orchard o) => OrchardDraft(
        name: o.name,
        code: o.code,
        plantingAreaCode: o.plantingAreaCode,
        areaHa: o.areaHa,
        plantedOn: o.plantedOn,
        address: o.address,
        latitude: o.latitude,
        longitude: o.longitude,
        notes: o.notes,
      );

  final String name;
  final String? code;
  final String? plantingAreaCode;
  final String? areaHa;
  final String? plantedOn;
  final String? address;
  final String? latitude;
  final String? longitude;
  final String? notes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': code,
        'planting_area_code': plantingAreaCode,
        'area_ha': areaHa,
        'planted_on': plantedOn,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'notes': notes,
      };
}

/// Đọc cặp tọa độ "vĩ độ, kinh độ" (dán từ Google Maps) hoặc một số độ thập phân.
/// Trả về null nếu không hợp lệ hoặc nằm ngoài phạm vi.
({String lat, String lon})? parseLatLon(String text) {
  final parts = text.trim().split(RegExp(r'[,;\s]+')).where((p) => p.isNotEmpty).toList();
  if (parts.length != 2) return null;
  final lat = double.tryParse(parts[0]);
  final lon = double.tryParse(parts[1]);
  if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) return null;
  return (lat: lat.toStringAsFixed(6), lon: lon.toStringAsFixed(6));
}

/// Giống và số cây nhập ngay trên form vườn.
class TreeInfo {
  const TreeInfo({this.varietyName, this.plantedYear, this.treeCount, this.bearingCount});

  final String? varietyName;
  final int? plantedYear;
  final int? treeCount;
  final int? bearingCount;

  bool get isEmpty => varietyName == null && plantedYear == null && treeCount == null && bearingCount == null;
}

/// Dữ liệu một khu vực. Mỗi vườn có một khu ngầm giữ giống và số cây; app không cho chia thêm khu.
class BlockDraft {
  const BlockDraft({
    required this.name,
    this.varietyName,
    this.areaHa,
    this.plantedYear,
    this.treeCount,
    this.bearingCount,
  });

  final String name;

  /// Tên giống; server tìm giống cùng tên hoặc thêm mới.
  final String? varietyName;
  final String? areaHa;
  final int? plantedYear;
  final int? treeCount;
  final int? bearingCount;

  Map<String, dynamic> toJson() => {
        ...infoJson(),
        'tree_count': treeCount,
        'bearing_count': bearingCount,
      };

  /// Phần sửa được bằng PUT; số cây đi riêng thành mốc số cây.
  Map<String, dynamic> infoJson() => {
        'name': name,
        'variety_name': varietyName,
        'area_ha': areaHa,
        'planted_year': plantedYear,
      };
}
