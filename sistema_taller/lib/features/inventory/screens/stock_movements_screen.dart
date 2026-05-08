import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/table_scroll.dart';

final _movementsProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  final query = db.select(db.inventoryMovements).join([
    innerJoin(db.products,
        db.products.id.equalsExp(db.inventoryMovements.productId)),
    leftOuterJoin(
        db.users, db.users.id.equalsExp(db.inventoryMovements.userId)),
  ]);
  query.orderBy([OrderingTerm.desc(db.inventoryMovements.createdAt)]);
  query.limit(500);
  return query.watch().map((rows) => rows
      .map((row) => (
            movement: row.readTable(db.inventoryMovements),
            product: row.readTable(db.products),
            user: row.readTableOrNull(db.users),
          ))
      .toList());
});

class StockMovementsScreen extends ConsumerStatefulWidget {
  const StockMovementsScreen({super.key});

  @override
  ConsumerState<StockMovementsScreen> createState() =>
      _StockMovementsScreenState();
}

class _StockMovementsScreenState extends ConsumerState<StockMovementsScreen> {
  String? _filterType; // null = Todos

  static const _filters = [
    (label: 'Todos', value: null),
    (label: 'Entradas', value: AppConstants.movTypeEntrada),
    (label: 'Ventas', value: AppConstants.movTypeVenta),
    (label: 'Salidas', value: AppConstants.movTypeSalida),
  ];

  Color _typeColor(String type) => switch (type) {
        AppConstants.movTypeEntrada => Colors.greenAccent,
        AppConstants.movTypeSalida => Colors.orangeAccent,
        AppConstants.movTypeVenta => Colors.blueAccent,
        _ => Colors.grey,
      };

  @override
  Widget build(BuildContext context) {
    final movAsync = ref.watch(_movementsProvider);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: const Text('Movimientos de Stock')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final isSelected = _filterType == f.value;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(f.label),
                      selected: isSelected,
                      onSelected: (_) =>
                          setState(() => _filterType = f.value),
                      selectedColor: primary.withOpacity(0.2),
                      checkmarkColor: primary,
                      labelStyle: TextStyle(
                        color: isSelected ? primary : null,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            // Table
            Expanded(
              child: movAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (rows) {
                  final filtered = _filterType == null
                      ? rows
                      : rows
                          .where((r) => r.movement.type == _filterType)
                          .toList();

                  if (filtered.isEmpty) {
                    return const Center(
                      child: Text('Sin movimientos registrados',
                          style: TextStyle(color: Colors.white38)),
                    );
                  }
                  return Align(
                    alignment: Alignment.topCenter,
                    child: Card(
                      child: TableScroll(
                        table: DataTable(
                        columns: const [
                          DataColumn(label: Text('Fecha')),
                          DataColumn(label: Text('Tipo')),
                          DataColumn(label: Text('Producto')),
                          DataColumn(label: Text('Cantidad')),
                          DataColumn(label: Text('Stock Prev.')),
                          DataColumn(label: Text('Stock Nuevo')),
                          DataColumn(label: Text('Usuario')),
                          DataColumn(label: Text('Notas')),
                        ],
                        rows: filtered.map((r) {
                          final m = r.movement;
                          final color = _typeColor(m.type);
                          return DataRow(cells: [
                            DataCell(Text(dateFormat.format(m.createdAt),
                                style: const TextStyle(fontSize: 12))),
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(m.type.toUpperCase(),
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                            )),
                            DataCell(Text(r.product.name,
                                style: const TextStyle(fontSize: 12))),
                            DataCell(Text(
                              '${m.qty > 0 ? "+" : ""}${m.qty}',
                              style: TextStyle(
                                  color: m.qty > 0
                                      ? Colors.greenAccent
                                      : Colors.orangeAccent,
                                  fontWeight: FontWeight.bold),
                            )),
                            DataCell(Text('${m.prevStock}')),
                            DataCell(Text('${m.newStock}')),
                            DataCell(Text(r.user?.fullName ?? '—',
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 12))),
                            DataCell(Text(
                                m.notes.isEmpty ? '—' : m.notes,
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 12))),
                          ]);
                        }).toList(),
                          ),
                        ),
                      ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
