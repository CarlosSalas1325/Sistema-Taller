import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/theme_provider.dart';

class AppShell extends ConsumerStatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _extended = true;

  static const _adminItems = [
    _NavItem(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard, label: 'Dashboard', path: '/dashboard'),
    _NavItem(icon: Icons.point_of_sale_outlined, activeIcon: Icons.point_of_sale, label: 'Ventas', path: '/sales'),
    _NavItem(icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2, label: 'Inventario', path: '/inventory'),
    _NavItem(icon: Icons.miscellaneous_services_outlined, activeIcon: Icons.miscellaneous_services, label: 'Servicios', path: '/services'),
    _NavItem(icon: Icons.car_repair_outlined, activeIcon: Icons.car_repair, label: 'Compatibilidad', path: '/compatibility'),
    _NavItem(icon: Icons.directions_car_outlined, activeIcon: Icons.directions_car, label: 'Vehículos', path: '/vehicles'),
    _NavItem(icon: Icons.bar_chart_outlined, activeIcon: Icons.bar_chart, label: 'Reportes', path: '/reports'),
  ];

  static const _bodegueroItems = [
    _NavItem(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard, label: 'Dashboard', path: '/dashboard'),
    _NavItem(icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2, label: 'Inventario', path: '/inventory'),
    _NavItem(icon: Icons.miscellaneous_services_outlined, activeIcon: Icons.miscellaneous_services, label: 'Servicios', path: '/services'),
    _NavItem(icon: Icons.car_repair_outlined, activeIcon: Icons.car_repair, label: 'Compatibilidad', path: '/compatibility'),
    _NavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long, label: 'Ver Ventas', path: '/sales'),
  ];

  int _selectedIndex(List<_NavItem> items, BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    for (int i = 0; i < items.length; i++) {
      if (location.startsWith(items[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final items = authState.isAdmin ? _adminItems : _bodegueroItems;
    final selectedIdx = _selectedIndex(items, context);

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: _extended ? 220 : 72,
            decoration: BoxDecoration(
              color: Theme.of(context).navigationRailTheme.backgroundColor ??
                  const Color(0xFF1A1A1A),
              border: const Border(
                right: BorderSide(color: Colors.white12, width: 1),
              ),
            ),
            child: Column(
              children: [
                // App logo / header
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                  child: Row(
                    mainAxisAlignment: _extended
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/BARRAZA.jpeg',
                          width: 36,
                          height: 36,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.build_circle,
                                color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                      if (_extended) ...[
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Barraza',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 8),

                // Nav items
                Expanded(
                  child: NavigationRail(
                    extended: _extended,
                    selectedIndex: selectedIdx,
                    onDestinationSelected: (i) =>
                        context.go(items[i].path),
                    destinations: items
                        .map((item) => NavigationRailDestination(
                              icon: Icon(item.icon),
                              selectedIcon: Icon(item.activeIcon),
                              label: Text(item.label),
                            ))
                        .toList(),
                    labelType: _extended
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    minWidth: 72,
                    minExtendedWidth: 220,
                  ),
                ),

                const Divider(height: 1),

                // User info + actions
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      if (_extended)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withOpacity(0.3),
                                child: Text(
                                  (authState.currentUser?.fullName
                                              .substring(0, 1) ??
                                          'U')
                                      .toUpperCase(),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      authState.currentUser?.fullName ?? '',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      authState.currentUser?.role
                                              .toUpperCase() ??
                                          '',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontSize: 10,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Theme toggle
                      Row(
                        mainAxisAlignment: _extended
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: () =>
                                ref.read(themeProvider.notifier).toggle(),
                            icon: Icon(
                              isDark ? Icons.light_mode : Icons.dark_mode,
                              color: Colors.white54,
                              size: 20,
                            ),
                            tooltip:
                                isDark ? 'Cambiar a tema claro' : 'Cambiar a tema oscuro',
                          ),
                          if (_extended)
                            Text(
                              isDark ? 'Tema claro' : 'Tema oscuro',
                              style: const TextStyle(
                                  color: Colors.white54, fontSize: 12),
                            ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: _extended
                            ? MainAxisAlignment.spaceBetween
                            : MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: () =>
                                setState(() => _extended = !_extended),
                            icon: Icon(
                              _extended
                                  ? Icons.chevron_left
                                  : Icons.chevron_right,
                              color: Colors.white54,
                            ),
                            tooltip: _extended ? 'Colapsar' : 'Expandir',
                          ),
                          if (_extended)
                            IconButton(
                              onPressed: () {
                                ref.read(authProvider.notifier).logout();
                                context.go('/login');
                              },
                              icon: const Icon(Icons.logout,
                                  color: Colors.white54),
                              tooltip: 'Cerrar sesión',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Main content
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String path;
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.path,
  });
}
