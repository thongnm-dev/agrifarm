import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/finance/domain/finance.dart';
import '../../features/guest/presentation/guest_providers.dart';
import '../network/api_exception.dart';
import 'sync_providers.dart';

/// Chạy một lượt đồng bộ và báo kết quả ngắn gọn.
Future<void> syncNow(WidgetRef ref, BuildContext context) async {
  // Không đăng nhập: không có gì để đồng bộ, dữ liệu trên máy luôn là mới nhất.
  if (ref.read(isGuestProvider)) return;
  final farm = ref.read(currentFarmProvider);
  try {
    final r = await ref.read(syncServiceProvider).run(farm.id, withMoney: canSeeMoney(farm.role));
    ref.read(offlineProvider.notifier).set(r.offline);
    ref.read(syncGenerationProvider.notifier).bumpIfChanged(r);
  } catch (e) {
    if (context.mounted) {
      final msg = e is ApiException ? e.message : '$e';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Đồng bộ chưa xong: $msg')));
    }
  }
}
