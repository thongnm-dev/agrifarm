import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/empty_state.dart';

/// WF-10 Thu chi. Nội dung (khoản thu/chi, tiền mua nhập kho, báo cáo) đến cùng module tài chính.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) => const EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Chưa có khoản thu chi nào',
        message: 'Chi phí vật tư, nhân công và doanh thu bán sầu riêng sẽ hiển thị ở đây.',
      );
}
