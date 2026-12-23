import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/config/env.dart';
import '../../../core/widgets/page_width.dart';

/// Chính sách quyền riêng tư (Luật 91/2025/QH15). Nằm sẵn trong app để đọc được khi không có mạng.
/// Đổi cách thu thập, chia sẻ hoặc xóa dữ liệu thì phải sửa nội dung này và ngày cập nhật.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const updated = '23/12/2026';

  static const sections = <(String, List<String>)>[
    ('Dữ liệu AgriFarm lưu', [
      'Tài khoản: họ tên, số điện thoại và mật khẩu đã mã hóa một chiều.',
      'Trang trại: vườn, vị trí vườn nếu bạn nhập, nhật ký, kho, thu chi, mùa vụ, số đo cảm biến và lịch sử tưới.',
      'Người khác do bạn nhập: tên, số điện thoại của người làm, người mua, nhà cung cấp. Hãy cho họ biết trước khi nhập.',
    ]),
    ('Dùng để làm gì', [
      'Để bạn ghi chép, xem báo cáo, đồng bộ giữa các máy và điều khiển tưới.',
      'AgriFarm không bán dữ liệu và không dùng dữ liệu để quảng cáo.',
    ]),
    ('Ai xem được', [
      'Thành viên bạn mời vào trang trại, theo vai trò bạn chọn. Công nhân không thấy số tiền.',
    ]),
    ('Dịch vụ bên ngoài', [
      'Dự báo thời tiết (Open-Meteo): nhận vị trí vườn đã làm tròn khoảng 1 km, không kèm tên hay số điện thoại.',
      'Trợ lý AI: chỉ khi chủ trang trại bật và đồng ý. Dịch vụ AI đã chọn nhận câu hỏi và số liệu tổng hợp của trang trại, không nhận tên hay số điện thoại thành viên.',
      'Tin nhắn mã xác nhận: khi bạn quên mật khẩu, đơn vị gửi tin nhận số điện thoại của bạn và mã.',
    ]),
    ('Khi dùng không đăng nhập', [
      'Dữ liệu chỉ nằm trên máy này và không gửi đi đâu. Xóa app là mất dữ liệu.',
    ]),
    ('Lưu bao lâu', [
      'Dữ liệu được giữ tới khi bạn xóa tài khoản.',
      'Khi xóa, tên, số điện thoại và các trang trại bạn làm chủ bị xóa ngay khỏi hệ thống đang chạy. Việc bạn đã ghi ở trang trại của người khác vẫn còn nhưng không gắn tên bạn.',
    ]),
    ('Quyền của bạn', [
      'Xem và sửa dữ liệu ngay trong app, xuất nhật ký canh tác ra PDF hoặc Excel.',
      'Rút lại đồng ý và xóa dữ liệu bất cứ lúc nào: Cài đặt, mục Xóa tài khoản.',
    ]),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chính sách quyền riêng tư')),
    body: ListView(
      padding: pagePadding(context, top: 8, bottom: 32),
      children: [
        const Text('Cập nhật ngày $updated', style: TextStyle(color: AppColors.textSecondary)),
        for (final (title, points) in [
          ...sections,
          if (Env.supportContact.isNotEmpty)
            ('Liên hệ', ['Hỏi về dữ liệu của bạn hoặc cần hỗ trợ: ${Env.supportContact}.']),
        ]) ...[
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(title, style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
          ),
          for (final p in points) Padding(padding: const EdgeInsets.only(top: 8), child: Text(p, style: const TextStyle(height: 1.5))),
        ],
      ],
    ),
  );
}
