import 'package:agrifarm/core/database/app_database.dart' hide Farm;
import 'package:agrifarm/core/network/api_client.dart';
import 'package:agrifarm/core/storage/token_storage.dart';
import 'package:agrifarm/features/farm/data/farm_repository.dart';
import 'package:agrifarm/features/farm/domain/farm.dart';
import 'package:agrifarm/features/finance/domain/finance.dart';
import 'package:agrifarm/features/members/domain/member.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quyền theo vai trò', () {
    expect(canWrite('WORKER'), isTrue);
    expect(canWrite('VIEWER'), isFalse);
    expect(canConfirm('WORKER'), isFalse);
    expect(canConfirm('MANAGER'), isTrue);
    expect(canSeeMoney('WORKER'), isFalse);
    expect(canSeeMoney('VIEWER'), isTrue);
    expect(canManageFarm('MANAGER'), isFalse);
    expect(canManageFarm('OWNER'), isTrue);
    expect(assignableRoles.keys, isNot(contains('OWNER')));
  });

  test('đọc danh sách thành viên và lời mời', () {
    final l = MemberList.fromJson({
      'members': [
        {'id': 'm1', 'user_id': 'u1', 'full_name': 'Chủ', 'phone': '0912', 'role': 'OWNER', 'is_me': true, 'version': 3},
        {'id': 'm2', 'user_id': 'u2', 'full_name': 'Ba', 'phone': '', 'role': 'WORKER', 'is_me': false, 'version': 4},
      ],
      'invitations': [
        {'id': 'i1', 'farm_id': 'f1', 'farm_name': 'TT', 'phone': '0913', 'full_name': null, 'role': 'VIEWER', 'invited_by': 'Chủ'},
      ],
    });
    expect(l.members.first.isMe, isTrue);
    expect(l.members.last.version, 4);
    expect(l.invitations.single.fullName, isNull);
    expect(l.invitations.single.role, 'VIEWER');
  });

  test('ghi nhớ trang trại đang dùng khi thuộc nhiều trang trại', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = FarmRepository(ApiClient(storage: TokenStorage(), onSessionExpired: () {}), db);
    await repo.saveJoined(const Farm(id: 'a', name: 'B trang trại', role: 'OWNER'));
    await repo.saveJoined(const Farm(id: 'b', name: 'A trang trại', role: 'WORKER'));
    expect((await repo.localPrimaryFarm())!.id, 'b');
    await repo.setPreferredFarm('a');
    expect((await repo.localPrimaryFarm())!.id, 'a');
    expect((await repo.localFarms()).map((f) => f.name), ['A trang trại', 'B trang trại']);
  });
}
