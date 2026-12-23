import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/util/formatters.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import '../../catalog/domain/catalog.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../members/presentation/invitations_card.dart';
import '../../shared_providers.dart';

/// WF-21 Onboarding: trang trại, vườn đầu tiên, mùa vụ hiện tại.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _steps = 3;
  int _step = 0;
  bool _busy = false;
  String? _error;
  String? _farmId;
  String? _orchardId;
  bool _inSeason = true;
  String? _stageId;
  List<CatalogEntry> _stages = const [];
  DateTime _seasonStart = DateTime(DateTime.now().year, DateTime.now().month);

  final _farmForm = GlobalKey<FormState>();
  final _orchardForm = GlobalKey<FormState>();
  final _farmName = TextEditingController();
  final _orchardName = TextEditingController(text: 'Vườn 1');
  final _area = TextEditingController();
  final _trees = TextEditingController();

  @override
  void dispose() {
    _farmName.dispose();
    _orchardName.dispose();
    _area.dispose();
    _trees.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    setState(() => _error = null);
    if (_step == 0) {
      if (!_farmForm.currentState!.validate()) return;
      setState(() => _busy = true);
      try {
        // Tạm giữ trang trại; chỉ chuyển vào app sau khi xong bước vườn.
        if (ref.read(isGuestProvider)) {
          // Không đăng nhập: trang trại và danh mục mặc định tạo ngay trên máy.
          _farmId = await ref.read(localFarmStoreProvider).create(_farmName.text);
          await ref.read(farmRepositoryProvider).setPreferredFarm(_farmId!);
        } else {
          final farm = await ref.read(farmRepositoryProvider).create(_farmName.text);
          _farmId = farm.id;
          // Nạp danh mục mặc định (giai đoạn sinh trưởng) cho bước 3.
          await ref.read(catalogRepositoryProvider).pull(farm.id);
        }
        // Đọc theo _farmId: lúc này app chưa có trang trại hiện tại nên catalogKindProvider chưa dùng được.
        _stages = await ref.read(catalogRepositoryProvider).watchKind(_farmId!, 'growth_stage').first;
        setState(() => _step = 1);
      } catch (e) {
        setState(() => _error = e.toString());
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (_step == 1) {
      if (!_orchardForm.currentState!.validate()) return;
      final repo = ref.read(orchardRepositoryProvider);
      final area = parseDecimalInput(_area.text);
      _orchardId = await repo.createOrchard(_farmId!, OrchardDraft(name: _orchardName.text.trim(), areaHa: area));
      // Số cây nằm ở khu vực: tạo sẵn một khu vực "Cả vườn" để Tổng quan không hiện "0 cây".
      final trees = int.tryParse(_trees.text.trim());
      if (trees != null && trees > 0) {
        await repo.createBlock(_farmId!, _orchardId!, BlockDraft(name: 'Cả vườn', areaHa: area, treeCount: trees));
      }
      setState(() => _step = 2);
      return;
    }
    if (_inSeason) {
      final stage = _stages.where((s) => s.id == _stageId).firstOrNull;
      await ref
          .read(cropCycleRepositoryProvider)
          .createCycle(
            farmId: _farmId!,
            orchardId: _orchardId!,
            name: 'Vụ ${_seasonStart.year}-${_seasonStart.year + 1}',
            startDate: isoDate(_seasonStart),
            initialStageId: stage?.id,
            initialStageName: stage?.name,
            initialStageCode: stage?.code,
          );
    }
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Bước ${_step + 1}/$_steps', style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (_step + 1) / _steps,
                color: AppColors.primary,
                backgroundColor: AppColors.outline,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: switch (_step) {
                  0 => _farmStep(),
                  1 => _orchardStep(),
                  _ => _seasonStep(),
                },
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                ),
              Row(
                children: [
                  if (_step >= 1)
                    Expanded(
                      child: OutlinedButton(onPressed: _busy ? null : _finish, child: const Text('Bỏ qua, nhập sau')),
                    ),
                  if (_step >= 1) const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _next,
                      child: _busy
                          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_step == _steps - 1 ? 'Hoàn tất' : 'Tiếp tục'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _farmStep() => Form(
    key: _farmForm,
    child: ListView(
      children: [
        // Người được chủ vườn mời (quản lý, công nhân) tham gia luôn, không cần tạo trang trại.
        const InvitationsCard(),
        Text(
          'Trang trại của bạn',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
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
          decoration: const InputDecoration(labelText: 'Tên trang trại', hintText: 'Ví dụ: Trang trại Phú Hữu'),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên trang trại' : null,
        ),
        if (ref.watch(isGuestProvider)) ...[
          const SizedBox(height: 16),
          const Text(
            'Bạn đang dùng không đăng nhập: dữ liệu chỉ lưu trên máy này.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/login'),
              child: const Text('Đã có tài khoản? Đăng nhập'),
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          // Chưa có trang trại thì chưa vào được Cài đặt, vẫn phải bỏ được tài khoản vừa tạo.
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/settings/delete-account'),
              child: const Text('Không dùng nữa? Xóa tài khoản'),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _seasonStep() {
    return ListView(
      children: [
        Text(
          'Mùa vụ hiện tại',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Giai đoạn chỉ là nhãn ghi chép; bạn tự xác nhận khi vườn chuyển giai đoạn.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _inSeason,
          onChanged: (v) => setState(() => _inSeason = v),
          title: const Text('Vườn đang trong vụ'),
          subtitle: const Text('Tắt nếu vườn đang chuẩn bị vào vụ mới'),
        ),
        if (_inSeason) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
                  isExpanded: true,
            initialValue: _stageId,
            decoration: const InputDecoration(labelText: 'Giai đoạn hiện tại'),
            items: [for (final s in _stages) DropdownMenuItem(value: s.id, child: Text(s.name))],
            onChanged: (v) => setState(() => _stageId = v),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _seasonStart,
                firstDate: DateTime(2015),
                lastDate: DateTime.now(),
                locale: const Locale('vi'),
              );
              if (d != null) setState(() => _seasonStart = d);
            },
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày bắt đầu vụ'),
              child: Text(formatDate(isoDate(_seasonStart))),
            ),
          ),
        ],
      ],
    );
  }

  Widget _orchardStep() => Form(
    key: _orchardForm,
    child: ListView(
      children: [
        Text('Vườn đầu tiên', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text(
          'Chia vườn thành nhiều khu vực, ghi giống cây sau ở màn chi tiết vườn.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _orchardName,
          decoration: const InputDecoration(labelText: 'Tên vườn'),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên vườn' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _area,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // Đơn vị nằm trong nhãn: suffixText chỉ hiện khi đã bấm vào ô.
          decoration: const InputDecoration(labelText: 'Diện tích (ha)', hintText: 'Ví dụ 1,5'),
          validator: (v) =>
              (v != null && v.trim().isNotEmpty && parseDecimalInput(v) == null) ? 'Diện tích không hợp lệ' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _trees,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Số cây (không bắt buộc)'),
          validator: (v) =>
              (v != null && v.trim().isNotEmpty && (int.tryParse(v.trim()) ?? -1) < 0) ? 'Nhập số nguyên, ví dụ 120' : null,
        ),
      ],
    ),
  );
}
