import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/widgets/table_scroll.dart';

final _productsProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  final query = db.select(db.products).join([
    leftOuterJoin(
        db.categories, db.categories.id.equalsExp(db.products.categoryId)),
  ]);
  query.orderBy([OrderingTerm.asc(db.products.name)]);
  return query
      .watch()
      .map((rows) => rows
          .map((row) => (
                product: row.readTable(db.products),
                category: row.readTableOrNull(db.categories),
              ))
          .toList());
});

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  String _searchQuery = '';
  int? _selectedCategoryId;

  Future<void> _showStockAdjustDialog(
      BuildContext context, Product product) async {
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    String movType = AppConstants.movTypeEntrada;
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(children: [
            const Icon(Icons.tune, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(product.name,
                  style: const TextStyle(fontSize: 15),
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          content: SizedBox(
            width: 340,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Current stock info
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(children: [
                      const Text('Stock actual: ',
                          style: TextStyle(fontSize: 13)),
                      Text('${product.stock} ${product.unit}',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // Entrada / Salida selector
                  const Text('Tipo de movimiento',
                      style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: _TypeButton(
                        label: 'Entrada',
                        icon: Icons.arrow_downward,
                        color: Colors.green,
                        selected:
                            movType == AppConstants.movTypeEntrada,
                        onTap: () => setDlg(() =>
                            movType = AppConstants.movTypeEntrada),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TypeButton(
                        label: 'Salida',
                        icon: Icons.arrow_upward,
                        color: Colors.orange,
                        selected:
                            movType == AppConstants.movTypeSalida,
                        onTap: () => setDlg(
                            () => movType = AppConstants.movTypeSalida),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),

                  // Quantity
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cantidad',
                      prefixIcon: Icon(Icons.numbers),
                      isDense: true,
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n <= 0) return 'Ingresa un número > 0';
                      if (movType == AppConstants.movTypeSalida &&
                          n > product.stock) {
                        return 'Sin suficiente stock (${product.stock})';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Notes
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                      prefixIcon: Icon(Icons.note_outlined),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final qty = int.parse(qtyCtrl.text.trim());
                final notes = notesCtrl.text.trim();
                final db = ref.read(databaseProvider);
                final userId =
                    ref.read(authProvider).currentUser?.id;
                if (userId == null) return;

                final prevStock = product.stock;
                final newStock = movType == AppConstants.movTypeEntrada
                    ? prevStock + qty
                    : prevStock - qty;

                await (db.update(db.products)
                      ..where((p) => p.id.equals(product.id)))
                    .write(ProductsCompanion(stock: Value(newStock)));

                await db.into(db.inventoryMovements).insert(
                      InventoryMovementsCompanion.insert(
                        productId: product.id,
                        type: movType,
                        qty: movType == AppConstants.movTypeEntrada
                            ? qty
                            : -qty,
                        prevStock: prevStock,
                        newStock: newStock,
                        userId: userId,
                        notes: Value(notes.isEmpty
                            ? 'Ajuste manual'
                            : notes),
                      ),
                    );

                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    qtyCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(_productsProvider);
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventario'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/inventory/movements'),
            icon: const Icon(Icons.history, size: 18),
            label: const Text('Movimientos'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => context.go('/inventory/purchase-order'),
            icon: const Icon(Icons.add_box_outlined, size: 18),
            label: const Text('Entrada Stock'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => context.go('/inventory/used-intake'),
            icon: const Icon(Icons.recycling, size: 18),
            label: const Text('Muelle Usado'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.withOpacity(0.85),
              foregroundColor: Colors.black,
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => context.go('/inventory/new'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nuevo Producto'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Search bar
            TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por código o nombre...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 16),

            // Table
            Expanded(
              child: productsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (rows) {
                  final filtered = rows.where((r) {
                    final q = _searchQuery.toLowerCase();
                    return q.isEmpty ||
                        r.product.name.toLowerCase().contains(q) ||
                        r.product.code.toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                        child: Text('No hay productos',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withOpacity(0.5))));
                  }

                  return Card(
                    child: TableScroll(
                      table: DataTable(
                        columns: const [
                          DataColumn(label: Text('Código')),
                          DataColumn(label: Text('Nombre')),
                          DataColumn(label: Text('Categoría')),
                          DataColumn(label: Text('Precio')),
                          DataColumn(label: Text('Stock')),
                          DataColumn(label: Text('Estado')),
                          DataColumn(label: Text('Acciones')),
                        ],
                          rows: filtered.map((r) {
                          final p = r.product;
                          final isLow = p.stock <= p.minStock;
                          return DataRow(cells: [
                            DataCell(Row(children: [
                              Text(p.code,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        fontFamily: 'monospace',
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withOpacity(0.8),
                                      )),
                              if (p.condition == 'usado') ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: Colors.orange, width: 0.5),
                                  ),
                                  child: const Text('USADO',
                                      style: TextStyle(
                                          fontSize: 9,
                                          color: Colors.orange,
                                          fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ])),
                            DataCell(Text(p.name)),
                            DataCell(Text(r.category?.name ?? '—',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.75),
                                    ))),
                            DataCell(Text(currency.format(p.salePrice))),
                            DataCell(
                              Row(children: [
                                if (isLow)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 4),
                                    child: Icon(Icons.warning_amber,
                                        color: Colors.orangeAccent,
                                        size: 16),
                                  ),
                                Text(
                                  '${p.stock} ${p.unit}',
                                  style: TextStyle(
                                    color: isLow
                                        ? Colors.orangeAccent
                                        : Theme.of(context).colorScheme.onSurface,
                                    fontWeight: isLow
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ]),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (p.isActive
                                          ? Colors.green
                                          : Colors.grey)
                                      .withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  p.isActive ? 'Activo' : 'Inactivo',
                                  style: TextStyle(
                                    color: p.isActive
                                        ? Colors.greenAccent
                                        : Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(Row(children: [
                              IconButton(
                                icon: const Icon(Icons.tune,
                                    size: 18),
                                onPressed: () =>
                                    _showStockAdjustDialog(context, p),
                                tooltip: 'Ajustar stock',
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined,
                                    size: 18),
                                onPressed: () => context
                                    .go('/inventory/edit/${p.id}'),
                                tooltip: 'Editar',
                              ),
                            ])),
                          ]);
                          }).toList(),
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

class _TypeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _TypeButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding:
            const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : Colors.grey.withOpacity(0.3),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? color : Colors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? color : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
