import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/storage/token_storage.dart';
import '../../farm/data/farm_repository.dart';
import '../../farm/domain/farm.dart';
import '../../members/data/members_repository.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(
      ref.watch(apiClientProvider),
      ref.watch(tokenStorageProvider),
    ));

final farmRepositoryProvider = Provider<FarmRepository>((ref) => FarmRepository(
      ref.watch(apiClientProvider),
      ref.watch(databaseProvider),
    ));

final membersRepositoryProvider = Provider<MembersRepository>((ref) => MembersRepository(ref.watch(apiClientProvider)));

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

/// Trang trại đang dùng. Chỉ gọi ở màn hình sau onboarding.
final currentFarmProvider = Provider<Farm>((ref) {
  final s = ref.watch(authControllerProvider).value;
  if (s is SignedIn && s.farm != null) return s.farm!;
  throw StateError('No current farm');
});

class AuthController extends AsyncNotifier<AuthState> {
  AuthRepository get _auth => ref.read(authRepositoryProvider);
  FarmRepository get _farms => ref.read(farmRepositoryProvider);

  @override
  Future<AuthState> build() async {
    final s = await _auth.currentSession();
    if (s == null) return const SignedOut();
    return _signedIn(s, await _farms.loadPrimaryFarm());
  }

  Future<void> login(String phone, String password) async {
    final s = await _auth.login(phone, password);
    state = AsyncData(_signedIn(s, await _farms.loadPrimaryFarm()));
  }

  Future<void> register({
    required String phone,
    required String password,
    required String fullName,
    required bool privacyConsent,
  }) async {
    final s = await _auth.register(
      phone: phone,
      password: password,
      fullName: fullName,
      privacyConsent: privacyConsent,
    );
    state = AsyncData(_signedIn(s, null));
  }

  Future<Farm> createFarm(String name) async {
    final f = await _farms.create(name);
    final cur = state.value;
    if (cur is SignedIn) state = AsyncData(cur.withFarm(f));
    return f;
  }

  /// Chấp nhận lời mời và chuyển sang trang trại đó.
  Future<Farm> joinFarm(String invitationId) async {
    final f = await ref.read(membersRepositoryProvider).accept(invitationId);
    await _farms.saveJoined(f);
    final cur = state.value;
    if (cur is SignedIn) state = AsyncData(cur.withFarm(f));
    return f;
  }

  Future<void> switchFarm(Farm f) async {
    await _farms.setPreferredFarm(f.id);
    final cur = state.value;
    if (cur is SignedIn) state = AsyncData(cur.withFarm(f));
  }

  /// Tải lại danh sách trang trại để cập nhật vai trò (được đổi vai trò, bị gỡ...).
  Future<void> refreshFarm() async {
    final cur = state.value;
    if (cur is! SignedIn) return;
    final f = await _farms.loadPrimaryFarm();
    final same = f?.id == cur.farm?.id && f?.role == cur.farm?.role && f?.name == cur.farm?.name;
    if (same) return;
    state = AsyncData(f == null ? cur.withoutFarm() : cur.withFarm(f));
  }

  Future<void> logout() async {
    await _auth.logout();
    await ref.read(databaseProvider).clearAll();
    state = const AsyncData(SignedOut());
  }

  void onSessionExpired() {
    _auth.logout();
    state = const AsyncData(
        SignedOut(reason: 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại'));
  }

  SignedIn _signedIn(StoredSession s, Farm? farm) => SignedIn(
        userId: s.userId,
        fullName: s.fullName,
        phone: s.phone,
        farm: farm,
      );
}
