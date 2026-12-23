import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/soft_widgets.dart';

/// Các màn chỉ dùng được khi có tài khoản: đường dẫn đầu → tên tính năng hiện cho người dùng.
const _accountOnly = {
  '/sync': null,
  '/weather': 'Dự báo thời tiết',
  '/iot/': 'Cảm biến và máy bơm',
  '/seasons': 'Báo cáo mùa vụ',
  '/assistant': 'Trợ lý rà soát dữ liệu',
  '/ledgers': 'Sổ công nợ',
  '/warehouses': 'Quản lý nhiều kho',
  '/stock/lots': 'Theo dõi lô và hạn dùng',
  '/purchase-orders': 'Đơn đặt hàng',
  '/settings/members': 'Thành viên và phân quyền',
  '/settings/allocation': 'Cách phân bổ chi phí chung',
  '/settings/diary-export': 'Xuất nhật ký canh tác',
  '/settings/password': 'Đổi mật khẩu',
  '/settings/delete-account': 'Xóa tài khoản',
  '/settings/duplicates': 'Gộp sản phẩm trùng',
};

/// Vì sao từng tính năng cần tài khoản, nói theo việc người dùng định làm.
String _reason(String feature) => switch (feature) {
  'Dự báo thời tiết' => 'Dự báo theo vị trí từng vườn được máy chủ tải về và gợi ý dời lịch phun khi sắp mưa, gió to.',
  'Cảm biến và máy bơm' => 'Bộ điều khiển ở vườn gửi số đo lên máy chủ. Có tài khoản mới xem được độ ẩm đất và bật tắt máy bơm từ xa.',
  'Trợ lý rà soát dữ liệu' => 'Trợ lý chạy trên máy chủ, đọc dữ liệu đã lưu để tìm chỗ ghi thiếu hoặc bất thường.',
  'Sổ công nợ' => 'Sổ công nợ gom phiếu bán, phiếu nhập và các lần trả tiền từ mọi máy của trang trại.',
  'Thành viên và phân quyền' => 'Người nhà và công nhân dùng chung trang trại trên máy của họ, mỗi người một vai trò.',
  'Xuất nhật ký canh tác' => 'File PDF, Excel được tạo trên máy chủ từ nhật ký đã xác nhận.',
  'Dòng tiền' => 'Dòng tiền tính theo ngày thu, trả thật, gồm cả công nợ, nên cần dữ liệu trên máy chủ.',
  _ when feature.startsWith('Báo cáo') => 'Báo cáo này được tính trên máy chủ từ toàn bộ dữ liệu các mùa vụ.',
  _ => 'Tính năng này chạy trên máy chủ nên cần có tài khoản.',
};

/// Đường dẫn thay thế khi người dùng không đăng nhập mở một màn cần tài khoản; null = mở bình thường.
String? guestRedirect(String location) {
  for (final e in _accountOnly.entries) {
    if (!location.startsWith(e.key)) continue;
    return Uri(path: '/account', queryParameters: e.value == null ? null : {'feature': e.value}).toString();
  }
  return null;
}

/// Màn giải thích dữ liệu đang chỉ nằm trên máy và mời tạo tài khoản.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, this.feature});
  final String? feature;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(feature ?? 'Dữ liệu trên máy')),
    body: AccountRequiredView(feature: feature),
  );
}

/// Phần thân dùng chung: cả màn, tab Tưới, và các tab báo cáo cần máy chủ.
class AccountRequiredView extends StatelessWidget {
  const AccountRequiredView({super.key, this.feature});

  /// Tên tính năng cần tài khoản; null = giới thiệu chung.
  final String? feature;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: IconBadge(feature == null ? Icons.phone_android : Icons.lock_open_outlined)),
        const SizedBox(height: 16),
        Text(
          feature == null ? 'Dữ liệu chỉ lưu trên máy này' : 'Tính năng này cần tài khoản',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          feature == null
              ? 'Mất máy hoặc gỡ app là mất dữ liệu. Có tài khoản thì dữ liệu được lưu lên máy chủ, dùng được trên máy khác '
                    'và có thêm thời tiết, cảm biến tưới, công nợ, thành viên.'
              : _reason(feature!),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        const Text(
          'Mọi thứ bạn đã ghi được giữ nguyên và chuyển vào tài khoản.',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        const AccountButtons(),
      ]),
    ),
  );
}

class AccountButtons extends StatelessWidget {
  const AccountButtons({super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    FilledButton(onPressed: () => context.push('/register'), child: const Text('Đăng ký tài khoản')),
    const SizedBox(height: 8),
    OutlinedButton(onPressed: () => context.push('/login'), child: const Text('Đã có tài khoản? Đăng nhập')),
  ]);
}

/// Dòng nhắc trên màn đăng nhập/đăng ký khi trên máy đang có dữ liệu ghi lúc chưa đăng nhập.
class KeepLocalDataNote extends StatelessWidget {
  const KeepLocalDataNote({super.key, required this.farmName});
  final String farmName;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(12)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.cloud_upload_outlined, color: AppColors.primary),
      const SizedBox(width: 8),
      Expanded(child: Text('Dữ liệu "$farmName" đang có trên máy sẽ được chuyển vào tài khoản này.')),
    ]),
  );
}
