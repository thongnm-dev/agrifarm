import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/sync/sync_providers.dart';
import '../features/auth/domain/auth_state.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/finance/domain/finance.dart';
import '../features/guest/presentation/guest_providers.dart';
import '../features/settings/data/simple_mode.dart';
import 'router.dart';
import 'theme.dart';
import 'package:flutter/services.dart';

class AgriFarmApp extends ConsumerStatefulWidget {
  const AgriFarmApp({super.key});

  @override
  ConsumerState<AgriFarmApp> createState() => _AgriFarmAppState();
}

class _AgriFarmAppState extends ConsumerState<AgriFarmApp>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Đồng bộ định kỳ khi app đang mở; đồng bộ nền sẽ thêm ở PR đồng bộ.
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => _sync());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  Future<void> _sync() async {
    final before = ref.read(authControllerProvider).value;
    if (before is! SignedIn || before.isGuest) return;
    try {
      // Cập nhật vai trò nếu chủ trang trại vừa đổi quyền hoặc gỡ khỏi trang trại.
      await ref.read(authControllerProvider.notifier).refreshFarm();
    } catch (_) {}
    final s = ref.read(authControllerProvider).value;
    if (s is! SignedIn || s.farm == null) return;
    try {
      final r = await ref.read(syncServiceProvider).run(s.farm!.id, withMoney: canSeeMoney(s.farm!.role));
      ref.read(offlineProvider.notifier).set(r.offline);
      ref.read(syncGenerationProvider.notifier).bumpIfChanged(r);
    } catch (_) {
      // Lỗi được ghi vào hàng đợi và hiển thị ở WF-18.
    }
  }

  bool? _phone;

  /// Điện thoại khóa dọc: cầm ngang ngoài vườn là vô ý, và màn ngang chỉ còn chỗ cho vài dòng. Máy tính bảng xoay tự do.
  void _lockOrientation(BuildContext context) {
    final shortest = MediaQuery.sizeOf(context).shortestSide;
    if (shortest == 0) return; // Khung đầu tiên trên Android chưa có kích thước.
    final phone = shortest < 600;
    if (phone == _phone) return;
    _phone = phone;
    SystemChrome.setPreferredOrientations(phone ? const [DeviceOrientation.portraitUp] : const []);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (prev, next) {
      final s = next.value;
      if (s is SignedIn && s.farm != null) _sync();
    });
    ref.watch(guestUpkeepProvider);
    return MaterialApp.router(
      title: 'AgriFarm',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Chế độ đơn giản: chữ to thêm một bậc so với cỡ chữ người dùng đặt trong máy.
      builder: (context, child) {
        _lockOrientation(context);
        if (!(ref.watch(simpleModeProvider).value ?? false)) return child!;
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * simpleModeTextBoost)),
          child: child!,
        );
      },
    );
  }
}
