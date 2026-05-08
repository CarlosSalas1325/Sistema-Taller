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
import '../../../core/widgets/table_scroll.dart';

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
  final _folioNotaCtrl = TextEditingController();
  final _fiscalRfcCtrl = TextEditingController();
  final _fiscalEmailCtrl = TextEditingController();
  final _primerAbonoCtrl = TextEditingController();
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

  double get _primerAbonoAmount {
    final v = double.tryParse(
            _primerAbonoCtrl.text.trim().replaceAll(',', '.')) ??
        0.0;
    if (total <= 0) return 0.0;
    return v.clamp(0.0, total);
  }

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

    // ── Diálogo de confirmación ──────────────────────────────────────────
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final customerName = _customerNameCtrl.text.trim();
        final folio = _folioNotaCtrl.text.trim();
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.receipt_long_outlined, size: 20),
              SizedBox(width: 8),
              Text('Confirmar venta'),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                // Cart items summary
                ..._cart.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.qty}× ${item.name}',
                              style: const TextStyle(fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            currency.format(item.subtotal),
                            style: const TextStyle(
                                fontSize: 13,
                                fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    )),
                const Divider(),
                if (customerName.isNotEmpty)
                  _PosDialogRow('Cliente', customerName),
                if (folio.isNotEmpty) _PosDialogRow('Nota', folio),
                _PosDialogRow(
                    'Tipo',
                    _saleType == AppConstants.saleTypeContado
                        ? 'Contado'
                        : 'Crédito'),
                _PosDialogRow('Pago', _payMethod.toUpperCase()),
                const SizedBox(height: 4),
                const Divider(),
                _PosDialogRow('Subtotal', currency.format(subtotal)),
                if (discountAmount > 0)
                  _PosDialogRow(
                    'Descuento ($_discountPct%)',
                    '- ${currency.format(discountAmount)}',
                    valueColor: Colors.orange.shade700,
                  ),
                if (_ivaApplied)
                  _PosDialogRow(
                    'IVA (${(AppConstants.ivaRate * 100).toStringAsFixed(0)}%)',
                    '+ ${currency.format(ivaAmount)}',
                  ),
                const SizedBox(height: 2),
                _PosDialogRow(
                  'TOTAL',
                  currency.format(total),
                  bold: true,
                  valueColor: Colors.green.shade600,
                ),
                if (_saleType == AppConstants.saleTypeCredito &&
                    _primerAbonoAmount > 0)
                  _PosDialogRow(
                    'Primer abono',
                    currency.format(_primerAbonoAmount),
                    valueColor: Colors.blue.shade600,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Confirmar venta'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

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
              folioNota: Value(_folioNotaCtrl.text.trim().isEmpty
                  ? null
                  : _folioNotaCtrl.text.trim()),
              fiscalRfc: Value(_ivaApplied && _fiscalRfcCtrl.text.trim().isNotEmpty
                  ? _fiscalRfcCtrl.text.trim()
                  : null),
              fiscalEmail: Value(_ivaApplied && _fiscalEmailCtrl.text.trim().isNotEmpty
                  ? _fiscalEmailCtrl.text.trim()
                  : null),
              discountPct: Value(isLealtad ? _discountPct.toDouble() : 0),
              subtotal: Value(subtotal),
              discountAmount: Value(discountAmount),
              ivaApplied: Value(_ivaApplied),
              ivaAmount: Value(ivaAmount),
              total: Value(total),
              paidAmount: Value(
                  _saleType == AppConstants.saleTypeContado
                      ? total
                      : _primerAbonoAmount),
              balance: Value(
                  _saleType == AppConstants.saleTypeContado
                      ? 0
                      : total - _primerAbonoAmount),
              status: Value(_saleType == AppConstants.saleTypeContado
                  ? AppConstants.saleStatusPagado
                  : _primerAbonoAmount > 0
                      ? AppConstants.saleStatusParcial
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

      // Register payment
      if (_saleType == AppConstants.saleTypeContado) {
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                saleId: saleId,
                method: Value(_payMethod),
                amount: total,
                userId: userId,
              ),
            );
      } else if (_primerAbonoAmount > 0) {
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                saleId: saleId,
                method: Value(_payMethod),
                amount: _primerAbonoAmount,
                userId: userId,
              ),
            );
      }

      if (mounted) {
        // Capture snapshots before clearing state
        final cartSnapshot = List<_CartItem>.from(_cart);
        final customerNameSnapshot = _customerNameCtrl.text.trim();
        final folioNotaSnapshot = _folioNotaCtrl.text.trim();
        final fiscalRfcSnapshot = _fiscalRfcCtrl.text.trim();
        final fiscalEmailSnapshot = _fiscalEmailCtrl.text.trim();
        final saleTypeSnapshot = _saleType;
        final payMethodSnapshot = _payMethod;
        final primerAbonoSnapshot = _primerAbonoAmount;
        final discountPctSnapshot = _discountPct;
        final subtotalSnapshot = subtotal;
        final discountAmountSnapshot = discountAmount;
        final ivaAppliedSnapshot = _ivaApplied;
        final ivaAmountSnapshot = ivaAmount;
        final totalSnapshot = total;

        setState(() {
          _cart.clear();
          _discountPct = 0;
          _ivaApplied = false;
          _loading = false;
        });
        _customerNameCtrl.clear();
        _folioNotaCtrl.clear();
        _fiscalRfcCtrl.clear();
        _fiscalEmailCtrl.clear();
        _primerAbonoCtrl.clear();

        if (mounted) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => _SaleReceiptDialog(
              saleNumber: saleNumber,
              posType: widget.posType,
              customerName: customerNameSnapshot.isEmpty
                  ? null
                  : customerNameSnapshot,
              folioNota: folioNotaSnapshot.isEmpty ? null : folioNotaSnapshot,
              fiscalRfc: ivaAppliedSnapshot && fiscalRfcSnapshot.isNotEmpty
                  ? fiscalRfcSnapshot
                  : null,
              fiscalEmail: ivaAppliedSnapshot && fiscalEmailSnapshot.isNotEmpty
                  ? fiscalEmailSnapshot
                  : null,
              items: cartSnapshot,
              isLealtad: isLealtad,
              discountPct: discountPctSnapshot,
              subtotal: subtotalSnapshot,
              discountAmount: discountAmountSnapshot,
              ivaApplied: ivaAppliedSnapshot,
              ivaAmount: ivaAmountSnapshot,
              total: totalSnapshot,
              saleType: saleTypeSnapshot,
              payMethod: payMethodSnapshot,
              primerAbono: primerAbonoSnapshot,
            ),
          );
        }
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
    _folioNotaCtrl.dispose();
    _fiscalRfcCtrl.dispose();
    _fiscalEmailCtrl.dispose();
    _primerAbonoCtrl.dispose();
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
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(context).dividerColor),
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
                              style: TextStyle(
                                  fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                            ),
                            trailing: Text(
                              currency.format(isProduct
                                  ? item.salePrice
                                  : item.price),
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface,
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
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.shopping_cart_outlined,
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.24), size: 48),
                                  SizedBox(height: 12),
                                  Text('Carrito vacío',
                                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
                                ],
                              ),
                            )
                          : TableScroll(
                              table: DataTable(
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
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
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
              child: SingleChildScrollView(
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

                  // Customer name + folio nota
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(
                            controller: _customerNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del cliente (opcional)',
                              prefixIcon: Icon(Icons.person_outline),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _folioNotaCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Folio de nota física (opcional)',
                              prefixIcon: Icon(Icons.receipt_long_outlined),
                              isDense: true,
                            ),
                          ),
                        ],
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

                  // Datos fiscales (visible solo con IVA activo)
                  if (_ivaApplied)
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                            color: Colors.orangeAccent.withOpacity(0.5)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: const [
                              Icon(Icons.article_outlined,
                                  size: 16, color: Colors.orangeAccent),
                              SizedBox(width: 6),
                              Text('Datos para factura',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orangeAccent)),
                            ]),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _fiscalRfcCtrl,
                              decoration: const InputDecoration(
                                labelText: 'RFC / Constancia de situación fiscal',
                                prefixIcon:
                                    Icon(Icons.badge_outlined),
                                isDense: true,
                                hintText: 'Ej: XAXX010101000',
                              ),
                              textCapitalization:
                                  TextCapitalization.characters,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _fiscalEmailCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Correo electrónico',
                                prefixIcon:
                                    Icon(Icons.email_outlined),
                                isDense: true,
                                hintText: 'cliente@correo.com',
                              ),
                              keyboardType: TextInputType.emailAddress,
                            ),
                          ],
                        ),
                      ),
                    ),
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
                          if (_saleType == AppConstants.saleTypeCredito) ...[
                            const Divider(),
                            const Text('Primer abono (opcional)',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _primerAbonoCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Monto del abono',
                                prefixIcon: Icon(Icons.payments_outlined),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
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
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              fontSize: isBold ? 15 : 13,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Theme.of(context).colorScheme.onSurface,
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

// ─── Confirmation dialog row ─────────────────────────────────────────────────

class _PosDialogRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;
  const _PosDialogRow(this.label, this.value,
      {this.bold = false, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7))),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontFamily: 'monospace',
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Sale Receipt Dialog ──────────────────────────────────────────────────────

class _SaleReceiptDialog extends StatelessWidget {
  final String saleNumber;
  final String posType;
  final String? customerName;
  final String? folioNota;
  final String? fiscalRfc;
  final String? fiscalEmail;
  final List<_CartItem> items;
  final bool isLealtad;
  final int discountPct;
  final double subtotal;
  final double discountAmount;
  final bool ivaApplied;
  final double ivaAmount;
  final double total;
  final String saleType;
  final String payMethod;
  final double primerAbono;

  const _SaleReceiptDialog({
    required this.saleNumber,
    required this.posType,
    required this.customerName,
    required this.folioNota,
    this.fiscalRfc,
    this.fiscalEmail,
    required this.items,
    required this.isLealtad,
    required this.discountPct,
    required this.subtotal,
    required this.discountAmount,
    required this.ivaApplied,
    required this.ivaAmount,
    required this.total,
    required this.saleType,
    required this.payMethod,
    required this.primerAbono,
  });

  String _payMethodLabel(String m) {
    switch (m) {
      case AppConstants.payMethodEfectivo:
        return 'Efectivo';
      case AppConstants.payMethodTransferencia:
        return 'Transferencia';
      default:
        return m;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final isCredito = saleType == AppConstants.saleTypeCredito;
    final balance = isCredito ? total - primerAbono : 0.0;
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final now = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Header ──
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(vertical: 24, horizontal: 24),
              decoration: BoxDecoration(
                color: primary,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_rounded,
                        color: Theme.of(context).colorScheme.onPrimary, size: 32),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Venta Registrada',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    saleNumber,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.7),
                      fontSize: 12,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(now,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.54), fontSize: 11)),
                ],
              ),
            ),

            // ── Body ──
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Type badges
                    Row(children: [
                      _ReceiptBadge(
                        label: isLealtad ? 'LEALTAD' : 'GENERAL',
                        color: isLealtad ? Colors.amber : Colors.blue,
                      ),
                      const SizedBox(width: 8),
                      _ReceiptBadge(
                        label: isCredito ? 'CRÉDITO' : 'CONTADO',
                        color: isCredito ? Colors.orange : Colors.green,
                      ),
                    ]),

                    if (customerName != null) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        Icon(Icons.person_outline,
                            size: 15,
                            color: onSurface.withOpacity(0.5)),
                        const SizedBox(width: 6),
                        Text(
                          customerName!,
                          style: TextStyle(
                              fontSize: 13,
                              color: onSurface.withOpacity(0.8)),
                        ),
                      ]),
                    ],

                    if (folioNota != null) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 15,
                            color: onSurface.withOpacity(0.5)),
                        const SizedBox(width: 6),
                        Text(
                          'Nota: $folioNota',
                          style: TextStyle(
                              fontSize: 13,
                              color: onSurface.withOpacity(0.8)),
                        ),
                      ]),
                    ],

                    // Datos fiscales
                    if (fiscalRfc != null || fiscalEmail != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: Colors.orangeAccent.withOpacity(0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(children: [
                              Icon(Icons.article_outlined,
                                  size: 13, color: Colors.orangeAccent),
                              SizedBox(width: 4),
                              Text('Datos para factura',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.orangeAccent,
                                      fontWeight: FontWeight.w600)),
                            ]),
                            if (fiscalRfc != null) ...[
                              const SizedBox(height: 4),
                              Text('RFC: $fiscalRfc',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: onSurface.withOpacity(0.8),
                                      fontFamily: 'monospace')),
                            ],
                            if (fiscalEmail != null) ...[
                              const SizedBox(height: 2),
                              Text('Correo: $fiscalEmail',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: onSurface.withOpacity(0.8))),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Items list
                    Text(
                      'ARTÍCULOS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: onSurface.withOpacity(0.4),
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...items.map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: primary.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Center(
                                child: Text(
                                  '${item.qty}',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: primary),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(item.name,
                                  style: TextStyle(
                                      fontSize: 13, color: onSurface)),
                            ),
                            Text(
                              currency.format(item.subtotal),
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: onSurface),
                            ),
                          ]),
                        )),

                    const SizedBox(height: 16),
                    Divider(color: onSurface.withOpacity(0.12)),
                    const SizedBox(height: 4),

                    // Financial breakdown
                    _ReceiptRow(
                        label: 'Subtotal',
                        value: currency.format(subtotal),
                        onSurface: onSurface),
                    if (isLealtad && discountPct > 0)
                      _ReceiptRow(
                        label: 'Descuento ($discountPct%)',
                        value: '- ${currency.format(discountAmount)}',
                        valueColor: Colors.green,
                        onSurface: onSurface,
                      ),
                    if (ivaApplied)
                      _ReceiptRow(
                        label: 'IVA (16%)',
                        value: '+ ${currency.format(ivaAmount)}',
                        valueColor: Colors.orange,
                        onSurface: onSurface,
                      ),
                    const SizedBox(height: 4),
                    _ReceiptRow(
                      label: 'TOTAL',
                      value: currency.format(total),
                      isBold: true,
                      valueColor: primary,
                      onSurface: onSurface,
                    ),

                    const SizedBox(height: 12),
                    Divider(color: onSurface.withOpacity(0.12)),
                    const SizedBox(height: 4),

                    // Payment info
                    if (!isCredito)
                      _ReceiptRow(
                        label: 'Método de pago',
                        value: _payMethodLabel(payMethod),
                        onSurface: onSurface,
                      ),
                    if (isCredito) ...[
                      if (primerAbono > 0)
                        _ReceiptRow(
                          label: 'Primer abono',
                          value: currency.format(primerAbono),
                          valueColor: Colors.green,
                          onSurface: onSurface,
                        ),
                      _ReceiptRow(
                        label:
                            balance > 0 ? 'Balance pendiente' : 'Saldado',
                        value: currency.format(balance),
                        isBold: balance > 0,
                        valueColor:
                            balance > 0 ? Colors.orange : Colors.green,
                        onSurface: onSurface,
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),

            // ── Footer ──
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Nueva venta',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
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

class _ReceiptBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _ReceiptBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;
  final Color onSurface;

  const _ReceiptRow({
    required this.label,
    required this.value,
    required this.onSurface,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.normal,
              color: onSurface.withOpacity(isBold ? 0.85 : 0.55),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 16 : 13,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.normal,
              color: valueColor ?? onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
