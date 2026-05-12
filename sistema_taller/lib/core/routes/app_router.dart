import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/inventory/screens/inventory_screen.dart';
import '../../features/inventory/screens/product_form_screen.dart';
import '../../features/inventory/screens/stock_movements_screen.dart';
import '../../features/inventory/screens/purchase_order_screen.dart';
import '../../features/inventory/screens/used_spring_intake_screen.dart';
import '../../features/sales/screens/sales_history_screen.dart';
import '../../features/sales/screens/pos_screen.dart';
import '../../features/sales/screens/cobros_screen.dart';
import '../../features/services/screens/services_screen.dart';
import '../../features/services/screens/service_form_screen.dart';
import '../../features/parts_compat/screens/compatibility_screen.dart';
import '../../features/reports/screens/reports_screen.dart';
import '../../features/vehicles/screens/vehicles_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/login',
    redirect: (context, state) {
      final isLoggedIn = authState.isAuthenticated;
      final isLoginRoute = state.matchedLocation == '/login';

      if (!isLoggedIn && !isLoginRoute) return '/login';
      if (isLoggedIn && isLoginRoute) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/inventory',
            builder: (context, state) => const InventoryScreen(),
          ),
          GoRoute(
            path: '/inventory/new',
            builder: (context, state) => const ProductFormScreen(),
          ),
          GoRoute(
            path: '/inventory/edit/:id',
            builder: (context, state) => ProductFormScreen(
              productId: int.tryParse(state.pathParameters['id'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/inventory/movements',
            builder: (context, state) => const StockMovementsScreen(),
          ),
          GoRoute(
            path: '/inventory/purchase-order',
            builder: (context, state) => const PurchaseOrderScreen(),
          ),
          GoRoute(
            path: '/inventory/used-intake',
            builder: (context, state) => const UsedSpringIntakeScreen(),
          ),
          GoRoute(
            path: '/sales',
            redirect: (context, state) {
              final isAdmin = authState.isAdmin;
              return isAdmin ? null : '/dashboard';
            },
            builder: (context, state) => const SalesHistoryScreen(),
          ),
          GoRoute(
            path: '/sales/pos/:type',
            redirect: (context, state) {
              final isAdmin = authState.isAdmin;
              return isAdmin ? null : '/dashboard';
            },
            builder: (context, state) => PosScreen(
              posType: state.pathParameters['type'] ?? 'general',
            ),
          ),
          GoRoute(
            path: '/sales/cobros',
            redirect: (context, state) {
              final isAdmin = authState.isAdmin;
              return isAdmin ? null : '/dashboard';
            },
            builder: (context, state) => const CobrosScreen(),
          ),
          GoRoute(
            path: '/services',
            builder: (context, state) => const ServicesScreen(),
          ),
          GoRoute(
            path: '/services/new',
            builder: (context, state) => const ServiceFormScreen(),
          ),
          GoRoute(
            path: '/services/edit/:id',
            builder: (context, state) => ServiceFormScreen(
              serviceId: int.tryParse(state.pathParameters['id'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/compatibility',
            builder: (context, state) => const CompatibilityScreen(),
          ),
          GoRoute(
            path: '/vehicles',
            redirect: (context, state) {
              final isAdmin = authState.isAdmin;
              return isAdmin ? null : '/dashboard';
            },
            builder: (context, state) => const VehiclesScreen(),
          ),
          GoRoute(
            path: '/reports',
            redirect: (context, state) {
              final isAdmin = authState.isAdmin;
              return isAdmin ? null : '/dashboard';
            },
            builder: (context, state) => const ReportsScreen(),
          ),
        ],
      ),
    ],
  );
});
