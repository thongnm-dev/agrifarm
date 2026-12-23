import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';
import '../../../core/widgets/soft_widgets.dart';
import '../domain/auth_state.dart';
import '../domain/deletion_preview.dart';
import 'auth_controller.dart';
import 'password_field.dart';

final deletionPreviewProvider = FutureProvider.autoDispose<DeletionPreview>(
  (ref) => ref.watch(authRepositoryProvider).deletionPreview(),
);

/// Xóa tài khoản ngay trong app: nói rõ mất gì, còn gì, rồi hỏi lại mật khẩu.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa tài khoản vĩnh viễn?'),
        content: const Text('Tài khoản và dữ liệu bị xóa ngay, không lấy lại được.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Giữ lại')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa vĩnh viễn', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Xong thì phiên kết thúc, router tự đưa về màn đăng nhập.
      await ref.read(authControllerProvider.notifier).deleteAccount(_password.text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = accountError(e));
      // Có thể vừa có người tham gia trang trại: tải lại phần cần xử lý trước.
      ref.invalidate(deletionPreviewProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = ref.watch(deletionPreviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Xóa tài khoản')),
      body: preview.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => LoadError(
          what: 'thông tin tài khoản',
          error: e,
          onRetry: () => ref.refresh(deletionPreviewProvider.future),
        ),
        data: (p) => ScrollWithActionBar(
          action: p.canDelete
              ? FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                  onPressed: _busy ? null : _submit,
                  child: const Text('Xóa tài khoản'),
                )
              : null,
          child: Form(
            key: _form,
            child: ListView(padding: pagePadding(context), children: p.canDelete ? _confirm(p) : _blocked(p)),
          ),
        ),
      ),
    );
  }

  List<Widget> _confirm(DeletionPreview p) {
    final s = ref.watch(syncSummaryProvider).value ?? const SyncSummary();
    final unsynced = s.pending + s.failed + s.conflicts;
    final owned = [for (final f in p.farms) if (f.isOwner) f.name];
    final joined = [for (final f in p.farms) if (!f.isOwner) f.name];
    return [
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Khi xóa tài khoản', style: TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
          const _Point(Icons.person_off_outlined, 'Tên, số điện thoại và mật khẩu của bạn bị xóa.'),
          if (owned.isNotEmpty)
            _Point(
              Icons.delete_outline,
              '${owned.join(', ')} bị xóa hết: vườn, nhật ký, kho, thu chi, mùa vụ, thiết bị tưới.',
            ),
          if (joined.isNotEmpty)
            _Point(
              Icons.logout,
              'Bạn rời ${joined.join(', ')}. Việc bạn đã ghi ở đó vẫn còn nhưng không hiện tên bạn.',
            ),
          if (unsynced > 0) _Point(Icons.sync_problem, 'Có $unsynced bản ghi trên máy chưa đồng bộ cũng sẽ mất.'),
          const _Point(Icons.block, 'Xóa ngay và không lấy lại được.'),
        ]),
      ),
      const SizedBox(height: 16),
      PasswordField(controller: _password, label: 'Mật khẩu của bạn', onSubmitted: _submit),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(_error!, style: const TextStyle(color: AppColors.error)),
      ],
    ];
  }

  /// Còn người khác đang dùng trang trại hoặc máy bơm đang tự chạy: phải xử lý trước.
  List<Widget> _blocked(DeletionPreview p) {
    final auth = ref.watch(authControllerProvider).value;
    final current = auth is SignedIn ? auth.farm?.id : null;
    Future<void> open(String path) async {
      await context.push(path);
      ref.invalidate(deletionPreviewProvider);
    }

    return [
      const Text('Cần làm trước khi xóa tài khoản', style: TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      const Text(
        'Bạn là chủ trang trại, xóa tài khoản sẽ xóa luôn trang trại.',
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 12),
      for (final f in p.farms)
        if (f.isOwner && (f.otherMembers > 0 || f.autoRules > 0))
          SoftCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(f.name, style: const TextStyle(fontSize: AppText.titleSmall, fontWeight: FontWeight.w700)),
              if (f.otherMembers > 0) ...[
                _Point(Icons.group_outlined, 'Còn ${f.otherMembers} người khác đang dùng. Hãy xóa họ khỏi trang trại.'),
                if (f.id == current)
                  OutlinedButton(onPressed: () => open('/settings/members'), child: const Text('Mở danh sách thành viên')),
              ],
              if (f.autoRules > 0)
                _Point(
                  Icons.water_drop_outlined,
                  'Còn ${f.autoRules} vùng đang bật tưới tự động. Hãy tắt ở tab Tưới để máy bơm không tự chạy.',
                ),
              if (f.id != current)
                const _Point(Icons.swap_horiz, 'Vào Cài đặt, chuyển sang trang trại này để xử lý.'),
            ]),
          ),
    ];
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 22, color: AppColors.textSecondary),
      const SizedBox(width: 12),
      Expanded(child: Text(text)),
    ]),
  );
}
