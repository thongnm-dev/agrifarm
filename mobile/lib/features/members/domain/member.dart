/// Thành viên trang trại và lời mời (Phase 1b).
class Member {
  const Member({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
    required this.isMe,
    required this.version,
    this.userId = '',
    this.canControlIrrigation = false,
  });

  /// Id thành viên trong trang trại (khác id tài khoản).
  final String id;

  /// Id tài khoản người dùng: dùng khi giao việc.
  final String userId;
  final String fullName;
  final String phone;
  final String role;
  final bool isMe;
  final int version;

  /// Được bật/tắt bơm, van và cấu hình tưới (chủ trang trại luôn có, người chỉ xem không bao giờ có).
  final bool canControlIrrigation;

  factory Member.fromJson(Map<String, dynamic> j) => Member(
    id: j['id'] as String,
    userId: j['user_id'] as String? ?? '',
    fullName: j['full_name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    role: j['role'] as String,
    isMe: j['is_me'] as bool? ?? false,
    version: (j['version'] as num?)?.toInt() ?? 0,
    canControlIrrigation: j['can_control_irrigation'] as bool? ?? false,
  );
}

class Invitation {
  const Invitation({
    required this.id,
    required this.farmId,
    required this.farmName,
    required this.phone,
    required this.role,
    required this.invitedBy,
    this.fullName,
  });

  final String id;
  final String farmId;
  final String farmName;
  final String phone;
  final String role;
  final String invitedBy;
  final String? fullName;

  factory Invitation.fromJson(Map<String, dynamic> j) => Invitation(
    id: j['id'] as String,
    farmId: j['farm_id'] as String,
    farmName: j['farm_name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    role: j['role'] as String,
    invitedBy: j['invited_by'] as String? ?? '',
    fullName: j['full_name'] as String?,
  );
}

class MemberList {
  const MemberList({required this.members, required this.invitations});
  final List<Member> members;
  final List<Invitation> invitations;

  factory MemberList.fromJson(Map<String, dynamic> j) => MemberList(
    members: (j['members'] as List? ?? const []).cast<Map<String, dynamic>>().map(Member.fromJson).toList(),
    invitations: (j['invitations'] as List? ?? const []).cast<Map<String, dynamic>>().map(Invitation.fromJson).toList(),
  );
}

/// Vai trò chủ trang trại có thể giao, kèm mô tả quyền ngắn gọn.
const assignableRoles = {
  'MANAGER': 'Ghi và xác nhận mọi bản ghi, xem tiền',
  'WORKER': 'Chỉ ghi bản nháp hoạt động và thu hoạch, không thấy tiền',
  'VIEWER': 'Chỉ xem, kể cả số tiền',
};
