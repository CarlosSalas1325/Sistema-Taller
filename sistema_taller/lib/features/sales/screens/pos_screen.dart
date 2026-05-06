import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/constants/app_constants.dart';

class _CartItem {
  final String type; // product | service
  final int itemId;
  final String name;
  final String code;
  double unitPrice;
  int qty;

  _CartItem({
    required this.type,
    required this.itemId,
    required this.name,
    required this.code,
    required this.unitPrice,
    this.qty = 1,
  });

  double get subtotal => unitPrice * qty;
}

class PosScreen extends ConsumerStatefulWidget {
  final String posType; // general | lealtad
  const PosScreen({super.key, required this.posType});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _searchCtrl = TextEditingController();
  final _customerNameCtrl = TextEditingController();
  final List<_CartItem> _cart = [];
  List _searchResults = [];
  int _discountPct = 0; // only for lealtad
  bool _ivaApplied = false;
  bool _loading = false;
  String _saleType = AppConstants.saleTypeContado;
  String _payMethod = AppConstants.payMethodEfectivo;

  bool get isLealtad => widget.posType == AppConstants.posTypeLoyalty;

  double get subtotal => _cart.fold(0.0, (s, i) => s + i.subtotal);
  double get discountAmount =>
      isLealtad ? subtotal * _discountPct / 100 : 0.0;
  double get afterDiscount => subtotal - discountAmount;
  double get ivaAmount =>
      _ivaApplied ? afterDiscount * AppConstants.ivaRate : 0.0;
  double get total => afterDiscount + ivaAmount;

  Future<void> _search(String query) async {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    final db = ref.read(databaseProvider);
    final q = query.toLowerCase();
    final products = await (db.select(db.products)
          ..where((p) =>
              p.isActive.equals(true) &
              (p.name.lower().contains(q) | p.code.lower().contains(q))))
        .get();
    final services = await (db.select(db.services)
          ..where((s) =>
              s.isActive.equals(true) &
              (s.name.lower().contains(q) | s.code.lower().contains(q))))
        .get();
    setState(() =>
        _searchResults = [...products.map((p) => (type: 'product', item: p)),
                          ...services.map((s) => (type: 'service', item: s))]);
  }

  void _addToCart(dynamic record) {
    if (record.type == 'product') {
      final p = record.item as Product;
      if (p.stock <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sin stock disponible')));
        return;
      }
      final idx = _cart.indexWhere(
          (c) => c.type == 'product' && c.itemId == p.id);
      if (idx >= 0) {
        if (_cart[idx].qty < p.stock) {
          setState(() => _cart[idx].qty++);
        }
      } else {
        setState(() => _cart.add(_CartItem(
              type: 'product',
              itemId: p.id,
              name: p.name,
              code: p.code,
              unitPrice: p.salePrice,
            )));
      }
    } else {
      final s = record.item as Service;
      final idx = _cart.indexWhere(
          (c) => c.type == 'service' && c.itemId == s.id);
      if (idx >= 0) {
        setState(() => _cart[idx].qty++);
      } else {
        setState(() => _cart.add(_CartItem(
              type: 'service',
              itemId: s.id,
              name: s.name,
              code: s.code,
              unitPrice: s.price,
            )));
      }
    }
    _searchCtrl.clear();
    setState(() => _searchResults = []);
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    final userId = ref.read(authProvider).currentUser!.id;

    try {
      final saleNumber =
          'V-${DateTime.now().millisecondsSinceEpoch}';
      final saleId = await db.into(db.sales).insert(
            SalesCompanion.insert(
              saleNumber: saleNumber,
              userId: userId,
              saleType: Value(_saleType),
              posType: Value(widget.posType),
              customerName: Value(_customerNameCtrl.text.trim().isEmpty
                  ? null
                  : _customerNameCtrl.text.trim()),
              discountPct: Value(isLealtad ? _discountPct.toDouble() : 0),
              subtotal: Value(subtotal),
              discountAmount: Value(discountAmount),
              ivaApplied: Value(_ivaApplied),
              ivaAmount: Value(ivaAmount),
              total: Value(total),
              paidAmount: Value(
                  _saleType == AppConstants.saleTypeContado ? total : 0),
              balance: Value(
                  _saleType == AppConstants.saleTypeContado ? 0 : total),
              status: Value(_saleType == AppConstants.saleTypeContado
                  ? AppConstants.saleStatusPagado
                  : AppConstants.saleStatusPendiente),
            ),
          );

      for (final item in _cart) {
        await db.into(db.saleItems).insert(
              SaleItemsCompanion.insert(
                saleId: saleId,
                itemType: Value(item.type),
                productId: Value(item.type == 'product' ? item.itemId : null),
                serviceId: Value(item.type == 'service' ? item.itemId : null),
                qty: Value(item.qty),
                unitPrice: item.unitPrice,
                discountPct: Value(isLealtad ? _discountPct.toDouble() : 0),
                subtotal: item.subtotal,
              ),
            );

        // Deduct stock for products
        if (item.type == 'product') {
          final product = await (db.select(db.products)
                ..where((p) => p.id.equals(item.itemId)))
              .getSingle();
          final newStock = product.stock - item.qty;
          await (db.update(db.products)
                ..where((p) => p.id.equals(item.itemId)))
              .write(ProductsCompanion(stock: Value(newStock)));

          await db.into(db.inventoryMovements).insert(
                InventoryMovementsCompanion.insert(
                  productId: item.itemId,
                  type: AppConstants.movTypeVenta,
                  qty: -item.qty,
                  prevStock: product.stock,
                  newStock: newStock,
                  referenceId: Value(saleId),
                  userId: userId,
                  notes: Value('Venta $saleNumber'),
                ),
              );
        }
      }

      // Register payment if contado
      if (_saleType == AppConstants.saleTypeContado) {
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                saleId: saleId,
                method: Value(_payMethod),
                amount: total,
                userId: userId,
              ),
            );
      }

      if (mounted) {
        setState(() {
          _cart.clear();
          _discountPct = 0;
          _ivaApplied = false;
        });
        _customerNameCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Venta $saleNumber registrada exitosamente'),
          backgroundColor: Colors.green.withOpacity(0.8),
        ));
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
    _searchCtrl.dispose();
    _customerNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final title = isLealtad ? 'POS — Cliente Lealtad' : 'POS — Público General';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(title),
            const SizedBox(width: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (isLealtad ? Colors.amber : Colors.blue)
                    .withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isLealtad ? 'LEALTAD' : 'GENERAL',
                style: TextStyle(
                  color: isLealtad ? Colors.amberAccent : Colors.blueAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/sales'),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: search + cart
            Expanded(
              flex: 6,
              child: Column(
                children: [
                  // Search
                  TextField(
                    controller: _searchCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'F2 — Buscar producto o servicio...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: _search,
                  ),
                  if (_searchResults.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16213E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _searchResults.length,
                        itemBuilder: (context, i) {
                          final r = _searchResults[i];
                          final isProduct = r.type == 'product';
                          final item = r.item;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              isProduct
                                  ? Icons.inventory_2_outlined
                                  : Icons.miscellaneous_services,
                              size: 18,
                              color: isProduct
                                  ? Colors.blueAccent
                                  : Colors.greenAccent,
                            ),
                            title: Text(item.name,
                                style: const TextStyle(fontSize: 13)),
                            subtitle: Text(
                              isProduct
                                  ? '${item.code} · Stock: ${item.stock}'
                                  : item.code,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white38),
                            ),
                            trailing: Text(
                              currency.format(isProduct
                                  ? item.salePrice
                                  : item.price),
                              style: const TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.bold),
                            ),
                            onTap: () => _addToCart(r),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Cart table
                  Expanded(
                    child: Card(
                      child: _cart.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.shopping_cart_outlined,
                                      color: Colors.white24, size: 48),
                                  SizedBox(height: 12),
                                  Text('Carrito vacío',
                                      style: TextStyle(color: Colors.white38)),
                                ],
                              ),
                            )
                          : SingleChildScrollView(
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Producto/Servicio')),
                                  DataColumn(label: Text('Precio Unit.')),
                                  DataColumn(label: Text('Cant.')),
                                  DataColumn(label: Text('Subtotal')),
                                  DataColumn(label: Text('')),
                                ],
                                rows: _cart.asMap().entries.map((entry) {
                                  final i = entry.key;
                                  final item = entry.value;
                                  return DataRow(cells: [
                                    DataCell(Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(item.name,
                                            style: const TextStyle(
                                                fontSize: 13)),
                                        Text(item.code,
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white38)),
                                      ],
                                    )),
                                    DataCell(Text(
                                        currency.format(item.unitPrice))),
                                    DataCell(Row(children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove, size: 16),
                                        onPressed: () => setState(() {
                                          if (item.qty > 1) {
                                            item.qty--;
                                          } else {
                                            _cart.removeAt(i);
                                          }
                                        }),
                                      ),
                                      Text('${item.qty}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 16),
                                        onPressed: () =>
                                            setState(() => item.qty++),
                                      ),
                                    ])),
                                    DataCell(Text(
                                        currency.format(item.subtotal),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold))),
                                    DataCell(IconButton(
                                      icon: const Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: Colors.redAccent),
                                      onPressed: () =>
                                          setState(() => _cart.removeAt(i)),
                                    )),
                                  ]);
                                }).toList(),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),

            // Right: totals + options
            SizedBox(
              width: 320,
              child: Column(
                children: [
                  // Discount (lealtad only)
                  if (isLealtad)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Descuento cliente lealtad',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              children: AppConstants.loyaltyDiscounts
                                  .map((d) => ChoiceChip(
                                        label: Text('$d%'),
                                        selected: _discountPct == d,
                                        onSelected: (sel) => setState(() =>
                                            _discountPct = sel ? d : 0),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),

                  // Customer name
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: _customerNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del cliente (opcional)',
                          prefixIcon: Icon(Icons.person_outline),
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // IVA toggle
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Agregar IVA 16%',
                            style: TextStyle(fontSize: 13)),
                        subtitle: const Text('(Para facturación)',
                            style: TextStyle(fontSize: 11)),
                        value: _ivaApplied,
                        onChanged: (v) => setState(() => _ivaApplied = v),
                        secondary: const Icon(Icons.receipt_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Sale type
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Tipo de venta',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                              child: RadioListTile<String>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Contado',
                                    style: TextStyle(fontSize: 13)),
                                value: AppConstants.saleTypeContado,
                                groupValue: _saleType,
                                onChanged: (v) =>
                                    setState(() => _saleType = v!),
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Crédito',
                                    style: TextStyle(fontSize: 13)),
                                value: AppConstants.saleTypeCredito,
                                groupValue: _saleType,
                                onChanged: (v) =>
                                    setState(() => _saleType = v!),
                              ),
                            ),
                          ]),
                          if (_saleType == AppConstants.saleTypeContado) ...[
                            const Divider(),
                            const Text('Método de pago',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _payMethod,
                              items: const [
                                DropdownMenuItem(
                                    value: 'efectivo',
                                    child: Text('Efectivo')),
                                DropdownMenuItem(
                                    value: 'transferencia',
                                    child: Text('Transferencia')),
                              ],
                              onChanged: (v) =>
                                  setState(() => _payMethod = v!),
                              decoration: const InputDecoration(isDense: true),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Totals summary
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _TotalRow(
                              label: 'Subtotal',
                              value: currency.format(subtotal)),
                          if (isLealtad && _discountPct > 0)
                            _TotalRow(
                                label: 'Descuento ($_discountPct%)',
                                value: '- ${currency.format(discountAmount)}',
                                valueColor: Colors.greenAccent),
                          if (_ivaApplied)
                            _TotalRow(
                                label: 'IVA (16%)',
                                value: '+ ${currency.format(ivaAmount)}',
                                valueColor: Colors.orangeAccent),
                          const Divider(),
                          _TotalRow(
                            label: 'TOTAL',
                            value: currency.format(total),
                            isBold: true,
                            valueColor:
                                Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Checkout button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: (_cart.isEmpty || _loading) ? null : _checkout,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        _saleType == AppConstants.saleTypeContado
                            ? 'COBRAR — F5'
                            : 'REGISTRAR CRÉDITO — F5',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: _cart.isEmpty
                          ? null
                          : () => setState(() => _cart.clear()),
                      icon: const Icon(Icons.clear_all, size: 18),
                      label: const Text('Limpiar carrito — Esc'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _TotalRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: isBold ? 15 : 13,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontSize: isBold ? 18 : 13,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
