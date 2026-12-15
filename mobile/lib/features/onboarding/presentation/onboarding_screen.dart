import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';

/// WF-21 Onboarding: tạo trang trại và vườn đầu tiên.
/// Bước "Mùa vụ hiện tại" được thêm cùng module mùa vụ.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _steps = 2;
  int _step = 0;
  bool _busy = false;
  String? _error;
  String? _farmId;

  final _farmForm = GlobalKey<FormState>();
  final _orchardForm = GlobalKey<FormState>();
  final _farmName = TextEditingController();
  final _orchardName = TextEditingController(text: 'Vườn 1');
  final _area = TextEditingController();

  @override
  void dispose() {
    _farmName.dispose();
    _orchardName.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    setState(() => _error = null);
    if (_step == 0) {
      if (!_farmForm.currentState!.validate()) return;
      setState(() => _busy = true);
      try {
        // Tạm giữ trang trại; chỉ chuyển vào app sau khi xong bước vườn.
        final farm = await ref.read(farmRepositoryProvider).create(_farmName.text);
        _farmId = farm.id;
        setState(() => _step = 1);
      } catch (e) {
        setState(() => _error = e.toString());
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (!_orchardForm.currentState!.validate()) return;
    await ref.read(orchardRepositoryProvider).createOrchard(
          _farmId!,
          OrchardDraft(
            name: _orchardName.text.trim(),
            areaHa: parseDecimalInput(_area.text),
          ),
        );
    await _finish();
  }

  Future<void> _finish() async {
    // Nạp lại phiên để router chuyển sang màn chính.
    ref.invalidate(authControllerProvider);
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Bước ${_step + 1}/$_steps',
                style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (_step + 1) / _steps,
              color: AppColors.primary,
              backgroundColor: AppColors.outline,
            ),
            const SizedBox(height: 24),
            Expanded(child: _step == 0 ? _farmStep() : _orchardStep()),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: const TextStyle(color: AppColors.error)),
              ),
            Row(children: [
              if (_step == 1)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _finish,
                    child: const Text('Bỏ qua, nhập sau'),
                  ),
                ),
              if (_step == 1) const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _next,
                  child: Text(_step == _steps - 1 ? 'HOÀN TẤT' : 'TIẾP TỤC'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _farmStep() => Form(
        key: _farmForm,
        child: ListView(children: [
          Text('Trang trại của bạn',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            'Giai đoạn sinh trưởng, loại công việc, đơn vị và phân loại thu hoạch '
            'mặc định sẽ được tạo sẵn. Bạn có thể đổi trong Cài đặt.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _farmName,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Tên trang trại', hintText: 'Ví dụ: Trang trại Phú Hữu'),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Vui lòng nhập tên trang trại'
                : null,
          ),
        ]),
      );

  Widget _orchardStep() => Form(
        key: _orchardForm,
        child: ListView(children: [
          Text('Vườn đầu tiên',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('Giống và số cây nhập theo khu vực ở màn chi tiết vườn.',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 24),
          TextFormField(
            controller: _orchardName,
            decoration: const InputDecoration(labelText: 'Tên vườn'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên vườn' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Diện tích', suffixText: 'ha'),
            validator: (v) => (v != null && v.trim().isNotEmpty && parseDecimalInput(v) == null)
                ? 'Diện tích không hợp lệ'
                : null,
          ),
        ]),
      );
}
