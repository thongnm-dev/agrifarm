import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_widgets.dart';

import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orchard/domain/orchard.dart';
import '../../orchard/presentation/orchard_providers.dart';
import 'assistant_providers.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/page_width.dart';

const _muted = TextStyle(color: AppColors.textSecondary, fontSize: 12);

/// Câu trả lời có thể dùng markdown nhẹ; app hiển thị chữ thường nên bỏ dấu in đậm.
String plainAnswer(String s) => s.replaceAll('**', '').replaceAll(RegExp(r'^#+\s*', multiLine: true), '');

/// Trợ lý rà soát dữ liệu (Phase 5): kiểm tra dữ liệu bằng luật (luôn có) và hỏi AI (khi được bật).
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  String? _orchardId;
  final _question = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _answer;
  String? _error;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask({required bool review}) async {
    final q = review ? '' : _question.text.trim();
    if (!review && q.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(assistantApiProvider).ask(q, _orchardId);
      if (!mounted) return;
      setState(() => _answer = r);
      if (!review) _question.clear();
      ref.invalidate(assistantStatusProvider);
      ref.invalidate(assistantHistoryProvider);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Bật (kèm nhà cung cấp) cần hộp thoại đồng ý; đổi nhà cung cấp cũng là đồng ý lại.
  /// Gói miễn phí (Gemini): nói rõ Google được dùng dữ liệu gửi lên trước khi đồng ý.
  Future<void> _setEnabled(bool v,
      {required String? provider, required String providerName, bool freeTier = false}) async {
    if (v) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Dùng $providerName?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Khi hỏi, máy chủ gửi số liệu tổng hợp của trang trại (tên trang trại, vườn, vật tư, số tiền, sản lượng, '
                  'giá bán) tới $providerName để phân tích. Không gửi tên hay số điện thoại của thành viên, '
                  'người mua, nhà cung cấp vật tư. Bạn có thể tắt bất cứ lúc nào.',
                ),
                if (freeTier) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Lưu ý gói miễn phí: Google được dùng dữ liệu gửi lên để cải thiện sản phẩm của Google, '
                    'và người đánh giá của Google có thể đọc. Không nên dùng nếu số liệu trang trại cần giữ kín. '
                    'Gói miễn phí giới hạn số lần hỏi, có lúc phải chờ rồi thử lại.',
                    style: TextStyle(color: AppColors.error),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Để sau')),
            FilledButton(style: dialogButtonStyle, onPressed: () => Navigator.pop(c, true), child: const Text('Đồng ý và bật')),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await ref.read(assistantApiProvider).setEnabled(v, provider: v ? provider : null);
      ref.invalidate(assistantStatusProvider);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final orchards = ref.watch(orchardsProvider).value ?? const <Orchard>[];
    final status = ref.watch(assistantStatusProvider);
    final checks = ref.watch(dataChecksProvider(_orchardId));
    final history = ref.watch(assistantHistoryProvider);
    final isOwner = ref.watch(currentFarmProvider).role == 'OWNER';
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: const Text('Trợ lý rà soát dữ liệu')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(assistantStatusProvider);
          ref.invalidate(dataChecksProvider(_orchardId));
          ref.invalidate(assistantHistoryProvider);
        },
        child: ListView(
          padding: pagePadding(context, top: 8, bottom: 32),
          children: [
            DropdownButtonFormField<String?>(
                  isExpanded: true,
              initialValue: _orchardId,
              decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.park_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Tất cả vườn')),
                for (final o in orchards) DropdownMenuItem(value: o.id, child: Text(o.name)),
              ],
              onChanged: (v) => setState(() => _orchardId = v),
            ),
            const SizedBox(height: 16),
            Text('Kiểm tra dữ liệu', style: title),
            const Text('Kiểm tra tự động bằng luật cố định, không dùng AI.', style: _muted),
            const SizedBox(height: 4),
            ...checks.when(
              loading: () => [const LinearProgressIndicator()],
              error: (e, _) => [LoadError(what: 'kết quả kiểm tra', error: e, onRetry: () => ref.refresh(dataChecksProvider(_orchardId).future), compact: true)],
              data: (items) => items.isEmpty
                  ? [const Text('Không thấy vấn đề nào. Dữ liệu đầy đủ để phân tích.')]
                  : [for (final f in items) _FindingCard(finding: f)],
            ),
            const SizedBox(height: 20),
            Text('Hỏi trợ lý AI', style: title),
            const SizedBox(height: 4),
            ...status.when(
              loading: () => [const LinearProgressIndicator()],
              error: (e, _) => [LoadError(what: 'trạng thái trợ lý', error: e, onRetry: () => ref.refresh(assistantStatusProvider.future), compact: true)],
              data: (s) => _askSection(context, s, isOwner),
            ),
            if (_answer != null) ...[const SizedBox(height: 12), _AnswerCard(conv: _answer!)],
            const SizedBox(height: 20),
            ...history.when(
              loading: () => const [],
              error: (_, _) => const [],
              data: (items) => [
                if (items.isNotEmpty) Text('Đã hỏi gần đây', style: title),
                for (final h in items)
                  if (h['id'] != _answer?['id'])
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text((h['question'] as String?)?.isNotEmpty == true ? h['question'] as String : 'Rà soát tổng quát'),
                      subtitle: Text(
                        '${h['asked_by'] ?? ''} · ${DateFormat('HH:mm dd/MM').format(DateTime.parse(h['created_at'] as String).toLocal())}',
                        style: _muted,
                      ),
                      children: [SelectableText(plainAnswer(h['answer'] as String? ?? ''))],
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _askSection(BuildContext context, Map<String, dynamic> s, bool isOwner) {
    if (s['available'] != true) {
      return const [Text('Máy chủ chưa cấu hình trợ lý AI. Phần kiểm tra dữ liệu ở trên vẫn dùng được.', style: _muted)];
    }
    final enabled = s['enabled'] == true;
    final left = ((s['daily_limit'] as num?) ?? 0) - ((s['used_today'] as num?) ?? 0);
    final providers = (s['providers'] as List? ?? const []).cast<Map<String, dynamic>>();
    final current = s['provider'] as String?;
    String nameOf(String? id) =>
        providers.firstWhere((p) => p['id'] == id, orElse: () => const {'name': 'nhà cung cấp AI'})['name'] as String;
    final model = providers.firstWhere((p) => p['id'] == current, orElse: () => const {})['model'] as String?;
    bool freeOf(String? id) => providers.any((p) => p['id'] == id && p['free_tier'] == true);
    return [
      if (isOwner && providers.length > 1)
        DropdownButtonFormField<String>(
          initialValue: current,
          isExpanded: true,
          decoration: const InputDecoration(isDense: true, labelText: 'Nhà cung cấp AI'),
          items: [
            for (final p in providers)
              DropdownMenuItem(
                value: p['id'] as String,
                child: Text('${p['name']} · ${p['model']}', overflow: TextOverflow.ellipsis),
              ),
          ],
          // Đang bật mà đổi nhà cung cấp: xin đồng ý lại với nhà cung cấp mới.
          onChanged: (v) => enabled && v != null && v != current
              ? _setEnabled(true, provider: v, providerName: nameOf(v), freeTier: freeOf(v))
              : null,
        ),
      if (isOwner)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Cho phép dùng trợ lý AI'),
          subtitle: Text('Gửi số liệu tổng hợp tới ${nameOf(current)} khi hỏi', style: _muted),
          value: enabled,
          onChanged: (v) =>
              _setEnabled(v, provider: current, providerName: nameOf(current), freeTier: freeOf(current)),
        ),
      if (freeOf(current))
        const Text(
          'Đang dùng gói miễn phí vì máy chủ chưa có khóa trả phí: Google được dùng dữ liệu gửi lên để cải thiện sản phẩm.',
          style: _muted,
        ),
      if (!enabled && !isOwner) const Text('Chủ trang trại chưa bật trợ lý AI.', style: _muted),
      if (enabled && !isOwner) Text('Đang dùng ${nameOf(current)}${model == null ? '' : ' · $model'}', style: _muted),
      if (enabled) ...[
        TextField(
          controller: _question,
          maxLength: 500,
          minLines: 1,
          maxLines: 4,
          enabled: !_busy,
          decoration: const InputDecoration(hintText: 'Ví dụ: Vì sao giá thành vụ này tăng?'),
        ),
        Row(
          children: [
            // Nút theo theme có chiều rộng tối thiểu vô hạn: phải nằm trong Expanded.
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy || left <= 0 ? null : () => _ask(review: false),
                icon: const Icon(Icons.send, size: 18),
                label: const Text('Hỏi'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || left <= 0 ? null : () => _ask(review: true),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: const Text('Rà soát tổng quát'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Còn ${left < 0 ? 0 : left} lượt hỏi hôm nay. AI có thể nhầm; hãy đối chiếu với báo cáo.', style: _muted),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        if (_error != null) Text(_error!, style: const TextStyle(color: AppColors.error)),
      ],
    ];
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({required this.finding});
  final Map<String, dynamic> finding;

  @override
  Widget build(BuildContext context) {
    final f = finding;
    final color = switch (f['severity']) {
      'HIGH' => AppColors.error,
      'MEDIUM' => AppColors.warning,
      _ => AppColors.textSecondary,
    };
    final items = (f['items'] as List? ?? const []).cast<String>();
    final count = (f['count'] as num?)?.toInt() ?? items.length;
    return Card(
      margin: const EdgeInsets.only(top: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: color, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(f['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(f['detail'] as String? ?? ''),
            for (final i in items) Text('• $i', style: const TextStyle(fontSize: 13)),
            if (count > items.length) Text('… và ${count - items.length} mục khác', style: _muted),
            const SizedBox(height: 4),
            Text(f['action'] as String? ?? '', style: const TextStyle(fontSize: 13, color: AppColors.primary)),
          ],
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.conv});
  final Map<String, dynamic> conv;

  @override
  Widget build(BuildContext context) {
    final q = conv['question'] as String? ?? '';
    return Card(
      color: AppColors.primary.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q.isEmpty ? 'Rà soát tổng quát' : q, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            SelectableText(plainAnswer(conv['answer'] as String? ?? '')),
          ],
        ),
      ),
    );
  }
}
