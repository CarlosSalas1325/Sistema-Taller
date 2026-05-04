import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/constants/app_constants.dart';

class _OrderLine {
  final Product product;
  int qty;
  double unitCost;
  _OrderLine({required this.product, this.qty = 1, required this.unitCost});
}

class PurchaseOrderScreen extends ConsumerStatefulWidget {
  const PurchaseOrderScreen({super.key});

  @override
  ConsumerState<PurchaseOrderScreen> createState() =>
      _PurchaseOrderScreenState();
}

class _PurchaseOrderScreenState extends ConsumerState<PurchaseOrderScreen> {
  final _supplierCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final List<_OrderLine> _lines = [];
  bool _loading = false;
  List<Product> _searchResults = [];

  Future<void> _searchProducts(String query) async {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    final db = ref.read(databaseProvider);
    final q = query.toLowerCase();
    final results = await (db.select(db.products)
          ..where((p) =>
              p.isActive.equals(true) &
              (p.name.lower().contains(q) | p.code.lower().contains(q))))
        .get();
    setState(() => _searchResults = results);
  }

  void _addProduct(Product p) {
    final existing = _lines.indexWhere((l) => l.product.id == p.id);
    if (existing >= 0) {
      setState(() => _lines[existing].qty++);
    } else {
      setState(() =>
          _lines.add(_OrderLine(product: p, unitCost: p.purchasePrice)));
    }
    _searchCtrl.clear();
    setState(() => _searchResults = []);
  }

  Future<void> _save() async {
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Agrega al menos un producto')));
      return;
    }
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    final userId = ref.read(authProvider).currentUser!.id;

    try {
      final totalCost = _lines.fold(
          0.0, (sum, l) => sum + (l.qty * l.unitCost));
      final orderNumber =
          'OC-${DateTime.now().millisecondsSinceEpoch}';

      final orderId = await db.into(db.purchaseOrders).insert(
            PurchaseOrdersCompanion.insert(
              orderNumber: orderNumber,
              supplierName: Value(_supplierCtrl.text.trim()),
              userId: userId,
              totalCost: Value(totalCost),
            ),
          );

      for (final line in _lines) {
        await db.into(db.purchaseOrderItems).insert(
              PurchaseOrderItemsCompanion.insert(
                orderId: orderId,
                productId: line.product.id,
                qtyReceived: line.qty,
                unitCost: Value(line.unitCost),
              ),
            );

        // Update stock
        final prevStock = line.product.stock;
        final newStock = prevStock + line.qty;
        await (db.update(db.products)
              ..where((p) => p.id.equals(line.product.id)))
            .write(ProductsCompanion(stock: Value(newStock)));

        // Movement
        await db.into(db.inventoryMovements).insert(
              InventoryMovementsCompanion.insert(
                productId: line.product.id,
                type: AppConstants.movTypeEntrada,
                qty: line.qty,
                prevStock: prevStock,
                newStock: newStock,
                referenceId: Value(orderId),
                userId: userId,
                notes: Value('Orden $orderNumber'),
              ),
            );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Orden $orderNumber registrada correctamente')),
        );
        context.go('/inventory');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold(0.0, (s, l) => s + l.qty * l.unitCost);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva Entrada de Stock'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/inventory'),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: product search
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Datos del proveedor',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _supplierCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del proveedor (opcional)',
                              prefixIcon: Icon(Icons.business_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Buscar producto',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _searchCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Código o nombre...',
                              prefixIcon: Icon(Icons.search),
                            ),
                            onChanged: _searchProducts,
                          ),
                          if (_searchResults.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              constraints:
                                  const BoxConstraints(maxHeight: 200),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16213E),
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: Colors.white12),
                              ),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: _searchResults.length,
                                itemBuilder: (context, i) {
                                  final p = _searchResults[i];
                                  return ListTile(
                                    dense: true,
                                    title: Text(p.name,
                                        style: const TextStyle(
                                            fontSize: 13)),
                                    subtitle: Text(p.code,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.white38)),
                                    trailing: Text(
                                        'Stock: ${p.stock}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white54)),
                                    onTap: () => _addProduct(p),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),

            // Right: order lines
            Expanded(
              flex: 4,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Líneas de la orden',
                          style:
                              Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      if (_lines.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Text('Busca y agrega productos',
                                style:
                                    TextStyle(color: Colors.white38)),
                          ),
                        )
                      else
                        ...(_lines.asMap().entries.map((entry) {
                          final i = entry.key;
                          final line = entry.value;
                          return Padding(
                            padding:
                                const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(line.product.name,
                                      style: const TextStyle(
                                          fontSize: 13)),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 80,
                                  child: TextFormField(
                                    initialValue:
                                        line.qty.toString(),
                                    decoration:
                                        const InputDecoration(
                                      labelText: 'Cant.',
                                      isDense: true,
                                    ),
                                    keyboardType:
                                        TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter
                                          .digitsOnly
                                    ],
                                    onChanged: (v) => setState(() =>
                                        line.qty =
                                            int.tryParse(v) ?? 1),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 100,
                                  child: TextFormField(
                                    initialValue: line.unitCost
                                        .toStringAsFixed(2),
                                    decoration:
                                        const InputDecoration(
                                      labelText: 'Costo',
                                      prefixText: r'$ ',
                                      isDense: true,
                                    ),
                                    keyboardType: const TextInputType
                                        .numberWithOptions(
                                        decimal: true),
                                    onChanged: (v) => setState(() =>
                                        line.unitCost =
                                            double.tryParse(v) ??
                                                0),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline,
                                      color: Colors.redAccent,
                                      size: 20),
                                  onPressed: () => setState(
                                      () => _lines.removeAt(i)),
                                ),
                              ],
                            ),
                          );
                        })),
                      const Divider(),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total costo: \$${total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15)),
                          ElevatedButton.icon(
                            onPressed: _loading ? null : _save,
                            icon: _loading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Icon(Icons.check_circle_outline),
                            label: const Text('Registrar entrada'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
