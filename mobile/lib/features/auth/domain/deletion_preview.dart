/// Điều gì xảy ra với các trang trại khi người dùng xóa tài khoản (GET /me/deletion).
class DeletionPreview {
  const DeletionPreview({required this.farms, required this.canDelete});

  final List<FarmImpact> farms;
  final bool canDelete;

  factory DeletionPreview.fromJson(Map<String, dynamic> j) => DeletionPreview(
    farms: [for (final f in j['farms'] as List? ?? const []) FarmImpact.fromJson(f as Map<String, dynamic>)],
    canDelete: j['can_delete'] == true,
  );
}

class FarmImpact {
  const FarmImpact({required this.id, required this.name, required this.isOwner, this.otherMembers = 0, this.autoRules = 0});

  final String id;
  final String name;

  /// Chủ trang trại: trang trại bị xóa cùng tài khoản. Người khác chỉ rời trang trại.
  final bool isOwner;
  final int otherMembers;
  final int autoRules;

  factory FarmImpact.fromJson(Map<String, dynamic> j) => FarmImpact(
    id: j['id'] as String,
    name: j['name'] as String,
    isOwner: j['role'] == 'OWNER',
    otherMembers: (j['other_members'] as num?)?.toInt() ?? 0,
    autoRules: (j['auto_rules'] as num?)?.toInt() ?? 0,
  );
}
