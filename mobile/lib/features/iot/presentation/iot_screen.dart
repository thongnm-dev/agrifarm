import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';

/// Tab IoT khi trang trại chưa có thiết bị: màn "Kết nối thiết bị" (WF mục 2).
/// Không hiển thị số đo mẫu.
class IotScreen extends StatelessWidget {
  const IotScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Lắp bộ điều khiển và cảm biến độ ẩm đất tại vườn.',
      'Cấp nguồn và kết nối Wi-Fi hoặc 4G cho thiết bị.',
      'Thêm thiết bị vào trang trại bằng mã trên vỏ hộp.',
      'Gán thiết bị cho vườn hoặc khu vực cần theo dõi.',
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      const Icon(Icons.sensors, size: 64, color: AppColors.primary),
      const SizedBox(height: 12),
      Text('Kết nối thiết bị',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text(
        'Theo dõi độ ẩm đất, nhiệt độ và điều khiển tưới cho từng vườn khi '
        'trang trại có thiết bị AgriFarm.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Các bước lắp đặt',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.primary,
                    child: Text('${i + 1}',
                        style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(steps[i])),
                ]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Vui lòng liên hệ hỗ trợ AgriFarm để được cấp thiết bị.'))),
        icon: const Icon(Icons.add),
        label: const Text('Thêm thiết bị'),
      ),
    ]);
  }
}
