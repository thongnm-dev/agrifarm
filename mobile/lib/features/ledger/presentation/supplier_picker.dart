import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../shared_providers.dart';
import '../../../core/widgets/app_tile.dart';
import '../../../core/widgets/controller_scope.dart';

final suppliersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final farm = ref.watch(currentFarmProvider);
  return ref.watch(financeRepositoryProvider).suppliers(farm.id);
});

/// Chọn nhà cung cấp hoặc thêm mới (thêm được khi mất mạng, đẩy lên trước phiếu nhập).
Future<Map<String, dynamic>?> pickSupplier(BuildContext context, WidgetRef ref) async {
  final list = await ref.read(suppliersProvider.future);
  if (!context.mounted) return null;
  final nameCtrl = TextEditingController();
  final picked = await showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => ControllerScope(controllers: [nameCtrl], child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Nhà cung cấp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppText.title)),
          for (final s in list)
            AppTile(
              leading: const Icon(Icons.store_outlined),
              title: Text(s['name'] as String),
              subtitle: s['phone'] == null ? null : Text(s['phone'] as String),
              onTap: () => Navigator.pop(ctx, s),
            ),
          const Divider(),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nhà cung cấp mới', hintText: 'Ví dụ Đại lý phân bón Hai Lúa'),
                ),
              ),
              IconButton.filled(
                icon: const Icon(Icons.add),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final farm = ref.read(currentFarmProvider);
                  final s = await ref.read(financeRepositoryProvider).createSupplier(farm.id, nameCtrl.text);
                  ref.invalidate(suppliersProvider);
                  if (ctx.mounted) Navigator.pop(ctx, s);
                },
              ),
            ],
          ),
        ],
      ),
    )),
  );
  return picked;
}
