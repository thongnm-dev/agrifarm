import '../../farm/domain/farm.dart';

/// Trạng thái phiên: chưa đăng nhập, đã đăng nhập nhưng chưa có trang trại, hoặc sẵn sàng.
sealed class AuthState {
  const AuthState();
}

class SignedOut extends AuthState {
  const SignedOut({this.reason});
  final String? reason;
}

class SignedIn extends AuthState {
  const SignedIn({
    required this.userId,
    required this.fullName,
    required this.phone,
    this.farm,
    this.isGuest = false,
  });

  final String userId;
  final String fullName;
  final String phone;

  /// Trang trại đang dùng (người dùng có thể thuộc nhiều trang trại); null = cần onboarding (WF-21).
  final Farm? farm;

  /// Dùng app không đăng nhập: mọi dữ liệu chỉ nằm trên máy này.
  final bool isGuest;

  bool get needsOnboarding => farm == null;

  SignedIn withFarm(Farm f) =>
      SignedIn(userId: userId, fullName: fullName, phone: phone, farm: f, isGuest: isGuest);

  SignedIn withoutFarm() => SignedIn(userId: userId, fullName: fullName, phone: phone, isGuest: isGuest);
}
