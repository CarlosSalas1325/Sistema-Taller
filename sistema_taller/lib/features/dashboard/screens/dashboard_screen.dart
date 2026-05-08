import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/constants/app_constants.dart';
import 'package:drift/drift.dart' hide Column, Table;

final _dashboardStatsProvider = FutureProvider.autoDispose((ref) async {
  final db = ref.watch(databaseProvider);

  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);

  // Sales today
  final salesToday = await (db.select(db.sales)
        ..where((s) => s.createdAt.isBiggerOrEqual(Variable(startOfDay))))
      .get();

  // Total revenue today (paid sales)
  final revenueToday = salesToday
      .where((s) => s.status == AppConstants.saleStatusPagado)
      .fold(0.0, (sum, s) => sum + s.total);

  // Pending credit
  final creditSales = await (db.select(db.sales)
        ..where((s) =>
            s.saleType.equals(AppConstants.saleTypeCredito) &
            s.status.isNotValue(AppConstants.saleStatusPagado)))
      .get();
  final pendingCredit = creditSales.fold(0.0, (sum, s) => sum + s.balance);

  // Low stock products
  final allProducts = await db.select(db.products).get();
  final lowStock = allProducts
      .where((p) => p.isActive && p.stock <= p.minStock)
      .length;

  // Monthly revenue
  final startOfMonth = DateTime(now.year, now.month, 1);
  final salesMonth = await (db.select(db.sales)
        ..where((s) =>
            s.createdAt.isBiggerOrEqual(Variable(startOfMonth)) &
            s.status.equals(AppConstants.saleStatusPagado)))
      .get();
  final revenueMonth = salesMonth.fold(0.0, (sum, s) => sum + s.total);

  // Recent movements
  final movements = await (db.select(db.inventoryMovements)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
        ..limit(5))
      .get();

  return _DashboardStats(
    salesTodayCount: salesToday.length,
    revenueToday: revenueToday,
    pendingCredit: pendingCredit,
    lowStockCount: lowStock,
    revenueMonth: revenueMonth,
    recentMovements: movements,
  );
});

class _DashboardStats {
  final int salesTodayCount;
  final double revenueToday;
  final double pendingCredit;
  final int lowStockCount;
  final double revenueMonth;
  final List recentMovements;

  _DashboardStats({
    required this.salesTodayCount,
    required this.revenueToday,
    required this.pendingCredit,
    required this.lowStockCount,
    required this.revenueMonth,
    required this.recentMovements,
  });
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final statsAsync = ref.watch(_dashboardStatsProvider);
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final isAdmin = authState.isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Bienvenido, ${authState.currentUser?.fullName.split(' ').first ?? ''}',
        ),
        actions: [
          Text(
            DateFormat('dd/MM/yyyy').format(DateTime.now()),
            style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor, fontSize: 13),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: statsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (stats) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stat cards
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  if (isAdmin) ...[
                    _StatCard(
                      icon: Icons.point_of_sale,
                      iconColor: Colors.greenAccent,
                      title: 'Ventas hoy',
                      value: stats.salesTodayCount.toString(),
                      subtitle: currency.format(stats.revenueToday),
                      onTap: () => context.go('/sales'),
                    ),
                    _StatCard(
                      icon: Icons.calendar_month,
                      iconColor: Colors.blueAccent,
                      title: 'Ingresos del mes',
                      value: currency.format(stats.revenueMonth),
                      onTap: () => context.go('/reports'),
                    ),
                    _StatCard(
                      icon: Icons.account_balance_wallet_outlined,
                      iconColor: Colors.orangeAccent,
                      title: 'Créditos pendientes',
                      value: currency.format(stats.pendingCredit),
                      onTap: () => context.go('/sales/cobros'),
                    ),
                  ],
                  _StatCard(
                    icon: Icons.warning_amber_rounded,
                    iconColor: stats.lowStockCount > 0
                        ? Colors.redAccent
                        : Colors.green,
                    title: 'Stock bajo',
                    value: stats.lowStockCount.toString(),
                    subtitle: stats.lowStockCount > 0
                        ? 'productos bajo mínimo'
                        : 'Inventario OK',
                    onTap: () => context.go('/inventory'),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Quick actions
              if (isAdmin) ...[
                Text('Acceso rápido',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _QuickAction(
                      icon: Icons.person_outline,
                      label: 'POS General',
                      color: Colors.blueAccent,
                      onTap: () => context.go('/sales/pos/general'),
                    ),
                    _QuickAction(
                      icon: Icons.star_outline,
                      label: 'POS Lealtad',
                      color: Colors.amberAccent,
                      onTap: () => context.go('/sales/pos/lealtad'),
                    ),
                    _QuickAction(
                      icon: Icons.payments_outlined,
                      label: 'Cobros Crédito',
                      color: Colors.greenAccent,
                      onTap: () => context.go('/sales/cobros'),
                    ),
                    _QuickAction(
                      icon: Icons.add_box_outlined,
                      label: 'Entrada Stock',
                      color: Colors.purpleAccent,
                      onTap: () => context.go('/inventory/purchase-order'),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ] else ...[
                Text('Acceso rápido',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _QuickAction(
                      icon: Icons.add_box_outlined,
                      label: 'Entrada Stock',
                      color: Colors.greenAccent,
                      onTap: () => context.go('/inventory/purchase-order'),
                    ),
                    _QuickAction(
                      icon: Icons.remove_circle_outline,
                      label: 'Salida Stock',
                      color: Colors.orangeAccent,
                      onTap: () => context.go('/inventory/movements'),
                    ),
                    _QuickAction(
                      icon: Icons.car_repair,
                      label: 'Compatibilidad',
                      color: Colors.blueAccent,
                      onTap: () => context.go('/compatibility'),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ],

              // Recent movements
              Text('Últimos movimientos de stock',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              if (stats.recentMovements.isEmpty)
                Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Sin movimientos recientes',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
                ))
              else
                Card(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: stats.recentMovements.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final m = stats.recentMovements[i];
                      final isEntry =
                          m.type == AppConstants.movTypeEntrada;
                      return ListTile(
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: (isEntry
                                  ? Colors.green
                                  : Colors.orange)
                              .withOpacity(0.2),
                          child: Icon(
                            isEntry
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            color: isEntry
                                ? Colors.greenAccent
                                : Colors.orangeAccent,
                            size: 18,
                          ),
                        ),
                        title: Text(
                          m.type.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Producto #${m.productId} · ${m.notes.isEmpty ? "Sin notas" : m.notes}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Text(
                          '${m.qty > 0 ? "+" : ""}${m.qty}',
                          style: TextStyle(
                            color: m.qty > 0
                                ? Colors.greenAccent
                                : Colors.orangeAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        child: Container(
          width: 220,
            height: 170,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(height: 16),
              Text(
                value,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(title,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 13)),
              if (subtitle != null)
                Text(subtitle!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 140,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
