import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/ledger/presentation/ledger_screens.dart';
import '../features/activity/presentation/activity_form_screen.dart';
import '../features/activity/presentation/activity_list.dart';
import '../features/auth/domain/auth_state.dart';
import '../features/inventory/presentation/duplicate_products_screen.dart';
import '../features/inventory/presentation/purchase_form_screen.dart';
import '../features/inventory/presentation/purchases_screen.dart';
import '../features/inventory/presentation/order_screens.dart';
import '../features/inventory/presentation/product_movements_screen.dart';
import '../features/inventory/presentation/stock_count_screen.dart';
import '../features/inventory/presentation/stock_screen.dart';
import '../features/catalog/presentation/product_form_screen.dart';
import '../features/crop_cycle/presentation/close_cycle_screen.dart';
import '../features/inventory/presentation/warehouse_screens.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/change_password_screen.dart';
import '../features/auth/presentation/delete_account_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/privacy_policy_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/finance/presentation/allocation_screen.dart';
import '../features/finance/presentation/finance_screen.dart';
import '../features/finance/presentation/reports_screen.dart';
import '../features/assistant/presentation/assistant_screen.dart';
import '../features/finance/presentation/season_screens.dart';
import '../features/finance/presentation/transaction_form_screen.dart';
import '../features/harvest/presentation/harvest_form_screen.dart';
import '../features/harvest/presentation/harvest_list_screen.dart';
import '../features/iot/presentation/device_screens.dart';
import '../features/iot/presentation/iot_screen.dart';
import '../features/iot/presentation/sensor_screens.dart';
import '../features/iot/presentation/rule_screens.dart';
import '../features/iot/presentation/zone_screens.dart';
import '../features/members/presentation/members_screen.dart';
import '../features/guest/presentation/account_required.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/orchard/presentation/block_form_screen.dart';
import '../features/orchard/presentation/orchard_detail_screen.dart';
import '../features/orchard/presentation/orchard_form_screen.dart';
import '../features/orchard/presentation/orchard_list_screen.dart';
import '../features/orchard/presentation/orchard_status_actions.dart';
import '../features/drafts/presentation/drafts_screen.dart';
import '../features/sales/presentation/sale_detail_screen.dart';
import '../features/sales/presentation/sale_form_screen.dart';
import '../features/settings/presentation/diary_export_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/sync/presentation/conflict_screen.dart';
import '../features/sync/presentation/sync_status_screen.dart';
import '../features/weather/presentation/weather_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/task/presentation/task_screens.dart';
import 'app_shell.dart';

/// Màn chờ khi đang đọc phiên đăng nhập.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;
      if (auth.isLoading && !auth.hasValue) return loc == '/splash' ? null : '/splash';
      final s = auth.value;
      const publicRoutes = {'/login', '/register', '/forgot-password'};
      // Chính sách mở được từ màn đăng ký lẫn Cài đặt.
      if (loc == '/privacy') return null;
      if (s is! SignedIn) return publicRoutes.contains(loc) ? null : '/login';
      // Đang dùng không đăng nhập vẫn mở được đăng nhập/đăng ký để chuyển dữ liệu lên tài khoản.
      if (s.isGuest && publicRoutes.contains(loc)) return null;
      if (s.needsOnboarding) return loc == '/onboarding' || loc == '/settings/delete-account' ? null : '/onboarding';
      if (publicRoutes.contains(loc) || loc == '/onboarding' || loc == '/splash') {
        return '/';
      }
      if (s.isGuest) return guestRedirect(loc);
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, s) => ForgotPasswordScreen(phone: s.uri.queryParameters['phone'] ?? ''),
      ),
      GoRoute(path: '/privacy', builder: (_, _) => const PrivacyPolicyScreen()),
      GoRoute(path: '/settings/password', builder: (_, _) => const ChangePasswordScreen()),
      GoRoute(path: '/settings/delete-account', builder: (_, _) => const DeleteAccountScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/account', builder: (_, s) => AccountScreen(feature: s.uri.queryParameters['feature'])),
      GoRoute(path: '/sync', builder: (_, _) => const SyncStatusScreen()),
      GoRoute(
        path: '/sync/conflict/:seq',
        builder: (_, s) => ConflictScreen(seq: int.parse(s.pathParameters['seq']!)),
      ),
      GoRoute(path: '/settings/members', builder: (_, _) => const MembersScreen()),
      GoRoute(path: '/settings/allocation', builder: (_, _) => const AllocationScreen()),
      GoRoute(
        path: '/settings/diary-export',
        builder: (_, s) => DiaryExportScreen(orchardId: s.uri.queryParameters['orchard']),
      ),
      GoRoute(path: '/seasons', builder: (_, s) => SeasonListScreen(orchardId: s.uri.queryParameters['orchard'])),
      GoRoute(path: '/seasons/:id', builder: (_, s) => SeasonReportScreen(cycleId: s.pathParameters['id']!)),
      GoRoute(path: '/settings/duplicates', builder: (_, _) => const DuplicateProductsScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/tasks', builder: (_, s) => TaskListScreen(orchardId: s.uri.queryParameters['orchard'])),
      GoRoute(path: '/tasks/new', builder: (_, s) => TaskFormScreen(orchardId: s.uri.queryParameters['orchard'])),
      GoRoute(path: '/tasks/:id/edit', builder: (_, s) => TaskFormScreen(taskId: s.pathParameters['id'])),
      GoRoute(path: '/orchards/new', builder: (_, _) => const OrchardFormScreen()),
      GoRoute(path: '/orchards/archived', builder: (_, _) => const ArchivedOrchardsScreen()),
      GoRoute(
        path: '/orchards/:id/edit',
        builder: (_, s) => OrchardFormScreen(orchardId: s.pathParameters['id']),
      ),
      GoRoute(path: '/weather', builder: (_, s) => WeatherScreen(orchardId: s.uri.queryParameters['orchard'])),
      GoRoute(path: '/weather/advisory-rule', builder: (_, _) => const AdvisoryRuleScreen()),
      GoRoute(
        path: '/activities/new',
        builder: (_, s) => ActivityFormScreen(
          typeCode: s.uri.queryParameters['type'],
          orchardId: s.uri.queryParameters['orchard'],
          taskId: s.uri.queryParameters['task'],
        ),
      ),
      GoRoute(
        path: '/activities/:id/edit',
        builder: (_, s) => ActivityFormScreen(editId: s.pathParameters['id']),
      ),
      GoRoute(path: '/drafts', builder: (_, s) => DraftsScreen(orchardId: s.uri.queryParameters['orchard'])),
      GoRoute(path: '/activities', builder: (_, _) => const ActivityLogScreen()),
      GoRoute(
        path: '/orchards/:id/activities',
        builder: (_, s) => ActivityLogScreen(orchardId: s.pathParameters['id'], title: 'Nhật ký vườn'),
      ),
      GoRoute(path: '/stock', builder: (_, _) => const StockScreen()),
      GoRoute(
        path: '/stock/products/:id',
        builder: (_, s) => ProductMovementsScreen(productId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/stock/products/:id/count',
        builder: (_, s) => StockCountScreen(productId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/stock/products/:id/edit',
        builder: (_, s) => ProductFormScreen(productId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/stock/lots',
        builder: (_, s) => LotsScreen(expiringOnly: s.uri.queryParameters['expiring'] == '1'),
      ),
      GoRoute(path: '/warehouses', builder: (_, _) => const WarehousesScreen()),
      GoRoute(path: '/purchase-orders', builder: (_, _) => const PurchaseOrdersScreen()),
      GoRoute(path: '/purchase-orders/new', builder: (_, _) => const PurchaseOrderFormScreen()),
      GoRoute(
        path: '/purchase-orders/:id',
        builder: (_, s) => PurchaseOrderDetailScreen(orderId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/finance/:id/edit',
        builder: (_, s) => TransactionFormScreen(editId: s.pathParameters['id']),
      ),
      GoRoute(
        path: '/finance/new',
        builder: (_, s) => TransactionFormScreen(
          orchardId: s.uri.queryParameters['orchard'],
          income: s.uri.queryParameters['income'] == '1',
        ),
      ),
      GoRoute(
        path: '/reports',
        builder: (_, s) => ReportsScreen(
          initialTab: ReportTab.parse(s.uri.queryParameters['tab']),
          orchardId: s.uri.queryParameters['orchard'],
        ),
      ),
      // Đường dẫn cũ của 4 màn báo cáo, nay là các tab của /reports.
      GoRoute(path: '/finance/report', redirect: (_, _) => '/reports'),
      GoRoute(path: '/finance/extended', redirect: (_, _) => '/reports?tab=detail'),
      GoRoute(
        path: '/analytics/seasons',
        redirect: (_, s) => Uri(path: '/reports', queryParameters: {'tab': 'seasons', ...s.uri.queryParameters}).toString(),
      ),
      GoRoute(
        path: '/analytics/trends',
        redirect: (_, s) => Uri(path: '/reports', queryParameters: {'tab': 'trends', ...s.uri.queryParameters}).toString(),
      ),
      GoRoute(path: '/assistant', builder: (_, _) => const AssistantScreen()),
      GoRoute(
        path: '/ledgers',
        builder: (_, s) => LedgerScreen(initialSide: s.uri.queryParameters['side'] ?? LedgerSide.receivables),
      ),
      GoRoute(
        path: '/ledgers/:side/:partyId',
        builder: (_, s) => PartyLedgerScreen(side: s.pathParameters['side']!, partyId: s.pathParameters['partyId']!),
      ),
      GoRoute(
        path: '/harvests',
        builder: (_, s) => HarvestListScreen(orchardId: s.uri.queryParameters['orchard']),
      ),
      GoRoute(
        path: '/harvests/:id/edit',
        builder: (_, s) => HarvestFormScreen(editId: s.pathParameters['id']),
      ),
      GoRoute(
        path: '/harvests/new',
        builder: (_, s) => HarvestFormScreen(orchardId: s.uri.queryParameters['orchard']),
      ),
      GoRoute(
        path: '/sales/new',
        builder: (_, s) =>
            SaleFormScreen(orchardId: s.uri.queryParameters['orchard'], harvestId: s.uri.queryParameters['harvest']),
      ),
      GoRoute(path: '/sales/:id/edit', builder: (_, s) => SaleFormScreen(editId: s.pathParameters['id'])),
      GoRoute(path: '/sales/:id', builder: (_, s) => SaleDetailScreen(saleId: s.pathParameters['id']!)),
      GoRoute(
        path: '/purchases',
        builder: (_, s) => PurchasesScreen(draftsOnly: s.uri.queryParameters['drafts'] == '1'),
      ),
      GoRoute(
        path: '/purchases/new',
        builder: (_, s) => PurchaseFormScreen(openingBalance: s.uri.queryParameters['opening'] == '1'),
      ),
      GoRoute(
        path: '/purchases/:id/edit',
        builder: (_, s) => PurchaseFormScreen(editId: s.pathParameters['id']),
      ),
      GoRoute(
        path: '/orchards/:id',
        builder: (_, s) => OrchardDetailScreen(
          orchardId: s.pathParameters['id']!,
          initialTab: int.tryParse(s.uri.queryParameters['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(path: '/iot/devices', builder: (_, _) => const DevicesScreen()),
      GoRoute(path: '/iot/devices/new', builder: (_, _) => const DeviceClaimScreen()),
      GoRoute(path: '/iot/devices/:id', builder: (_, s) => DeviceDetailScreen(deviceId: s.pathParameters['id']!)),
      GoRoute(path: '/iot/pumps', builder: (_, _) => const PumpsScreen()),
      GoRoute(path: '/iot/pumps/new', builder: (_, _) => const PumpFormScreen()),
      GoRoute(path: '/iot/pumps/:id/edit', builder: (_, s) => PumpFormScreen(pumpId: s.pathParameters['id'])),
      GoRoute(path: '/iot/zones/new', builder: (_, _) => const ZoneFormScreen()),
      GoRoute(path: '/iot/zones/:id', builder: (_, s) => ZoneDetailScreen(zoneId: s.pathParameters['id']!)),
      GoRoute(path: '/iot/zones/:id/rule', builder: (_, s) => RuleScreen(zoneId: s.pathParameters['id']!)),
      GoRoute(path: '/iot/irrigation-log', builder: (_, _) => const IrrigationLogScreen()),
      GoRoute(path: '/iot/zones/:id/edit', builder: (_, s) => ZoneFormScreen(zoneId: s.pathParameters['id'])),
      GoRoute(path: '/iot/sensors/:id', builder: (_, s) => SensorHistoryScreen(sensorId: s.pathParameters['id']!)),
      GoRoute(
        path: '/iot/sensors/:id/settings',
        builder: (_, s) => SensorSettingsScreen(sensorId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orchards/:id/blocks/:blockId',
        builder: (_, s) => BlockFormScreen(orchardId: s.pathParameters['id']!, blockId: s.pathParameters['blockId']!),
      ),
      GoRoute(
        path: '/orchards/:id/close-season',
        builder: (_, s) => CloseCycleScreen(orchardId: s.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (_, _) => const DashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/orchards', builder: (_, _) => const OrchardListScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/finance', builder: (_, _) => const FinanceScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/iot', builder: (_, s) => IotScreen(orchardId: s.uri.queryParameters['orchard'])),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())],
          ),
        ],
      ),
    ],
  );
});
