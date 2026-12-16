import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../farm/domain/farm.dart';
import '../domain/member.dart';

/// Thành viên và lời mời cần mạng: server là nơi quyết định quyền.
class MembersRepository {
  MembersRepository(this._api);

  final ApiClient _api;

  Future<MemberList> list(String farmId) async => MemberList.fromJson(await _api.get('/farms/$farmId/members'));

  Future<void> invite(String farmId, {required String phone, required String role, String? fullName}) =>
      _api.post(
        '/farms/$farmId/members/invitations',
        body: {
          'id': const Uuid().v4(),
          'phone': phone.trim(),
          'role': role,
          if (fullName != null && fullName.trim().isNotEmpty) 'full_name': fullName.trim(),
        },
      );

  Future<void> revoke(String farmId, String invitationId) =>
      _api.post('/farms/$farmId/members/invitations/$invitationId/revoke');

  Future<void> changeRole(String farmId, Member m, String role) =>
      _api.put('/farms/$farmId/members/${m.id}/role', body: {'role': role, 'version': m.version});

  Future<void> setIrrigation(String farmId, String memberId, bool allowed) =>
      _api.put('/farms/$farmId/members/$memberId/irrigation', body: {'allowed': allowed});

  Future<void> remove(String farmId, String memberId) => _api.post('/farms/$farmId/members/$memberId/remove');

  Future<void> leave(String farmId) => _api.post('/farms/$farmId/leave');

  Future<List<Invitation>> myInvitations() async {
    final res = await _api.get('/invitations');
    return (res['items'] as List? ?? const []).cast<Map<String, dynamic>>().map(Invitation.fromJson).toList();
  }

  Future<Farm> accept(String invitationId) async => Farm.fromJson(await _api.post('/invitations/$invitationId/accept'));

  Future<void> decline(String invitationId) => _api.post('/invitations/$invitationId/decline');
}
