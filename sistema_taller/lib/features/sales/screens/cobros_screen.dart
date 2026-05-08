import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/table_scroll.dart';

final _creditSalesProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.sales)
        ..where((s) =>
            s.saleType.equals(AppConstants.saleTypeCredito) &
            s.status.isNotValue(AppConstants.saleStatusPagado))
        ..orderBy([(s) => OrderingTerm.desc(s.createdAt)]))
      .watch();
});

class CobrosScreen extends ConsumerStatefulWidget {
  const CobrosScreen({super.key});

  @override
  ConsumerState<CobrosScreen> createState() => _CobrosScreenState();
}

class _CobrosScreenState extends ConsumerState<CobrosScreen> {
  int? _selectedSaleId;
  String _searchQuery = '';
  final _amountCtrl = TextEditingController();
  String _payMethod = AppConstants.payMethodEfectivo;
  bool _loading = false;

  Future<void> _registerPayment() async {
    if (_selectedSaleId == null) return;
    final amount = double.tryParse(_amountCtrl.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingresa un monto válido')));
      return;
    }

    final db = ref.read(databaseProvider);
    final sale = await (db.select(db.sales)
          ..where((s) => s.id.equals(_selectedSaleId!)))
        .getSingle();

    final effectiveAmount = amount > sale.balance ? sale.balance : amount;
    final newBalance = sale.balance - effectiveAmount;
    final newStatus = newBalance <= 0
        ? AppConstants.saleStatusPagado
        : AppConstants.saleStatusParcial;

    if (!mounted) return;

    // ── Diálogo de confirmación ──────────────────────────────────────────
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.receipt_long_outlined, size: 20),
            SizedBox(width: 8),
            Text('Confirmar abono'),
          ],
        ),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Divider(),
              const SizedBox(height: 4),
              _DialogRow('Venta', sale.saleNumber, mono: true),
              if (sale.folioNota != null)
                _DialogRow('Nota', sale.folioNota!),
              _DialogRow('Cliente', sale.customerName ?? '—'),
              const SizedBox(height: 4),
              const Divider(),
              const SizedBox(height: 4),
              _DialogRow('Saldo actual', currency.format(sale.balance),
                  valueColor: Colors.red.shade400),
              _DialogRow(
                  'Abono a registrar', currency.format(effectiveAmount),
                  valueColor: Colors.green.shade600, bold: true),
              _DialogRow('Método de pago', _payMethod.toUpperCase()),
              const SizedBox(height: 4),
              const Divider(),
              const SizedBox(height: 4),
              _DialogRow('Saldo restante', currency.format(newBalance),
                  valueColor: newBalance <= 0
                      ? Colors.green.shade600
                      : Colors.orange.shade700,
                  bold: true),
              _DialogRow('Nuevo estado', newStatus.toUpperCase(),
                  valueColor: newBalance <= 0
                      ? Colors.green.shade600
                      : Colors.orange.shade700),
              if (amount > sale.balance) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: Colors.amber.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          color: Colors.amber, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'El monto supera el saldo. Se cobrará solo ${currency.format(effectiveAmount)}.',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.amber),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
            label: const Text('Confirmar cobro'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // ── Registro en base de datos ────────────────────────────────────────
    setState(() => _loading = true);
    final userId = ref.read(authProvider).currentUser!.id;
    final newPaid = sale.paidAmount + effectiveAmount;

    try {
      await db.into(db.payments).insert(
            PaymentsCompanion.insert(
              saleId: _selectedSaleId!,
              method: Value(_payMethod),
              amount: effectiveAmount,
              userId: userId,
            ),
          );

      await (db.update(db.sales)
            ..where((s) => s.id.equals(_selectedSaleId!)))
          .write(SalesCompanion(
        paidAmount: Value(newPaid),
        balance: Value(newBalance),
        status: Value(newStatus),
      ));

      if (mounted) {
        _amountCtrl.clear();
        setState(() => _selectedSaleId = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Abono de \$${effectiveAmount.toStringAsFixed(2)} registrado'),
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
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(_creditSalesProvider);
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final dateFormat = DateFormat('dd/MM/yy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cobros — Créditos Pendientes'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/sales'),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: pending credit list
            Expanded(
              flex: 6,
              child: Card(
                child: salesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                  data: (sales) {
                    if (sales.isEmpty) {
                      return Center(
                          child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text('Sin créditos pendientes',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withOpacity(0.6))),
                      ));
                    }
                    final filtered = sales.where((s) {
                      if (_searchQuery.isEmpty) return true;
                      final q = _searchQuery.toLowerCase();
                      return (s.customerName ?? '').toLowerCase().contains(q) ||
                          s.saleNumber.toLowerCase().contains(q) ||
                          (s.folioNota ?? '').toLowerCase().contains(q);
                    }).toList();
                    return Column(
                      children: [
                        Padding(
                          padding:
                              const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText:
                                  'Buscar por cliente o folio de nota...',
                              prefixIcon: Icon(Icons.search),
                              isDense: true,
                            ),
                            onChanged: (v) =>
                                setState(() => _searchQuery = v),
                          ),
                        ),
                        Expanded(
                          child: TableScroll(
                            table: DataTable(
                              showCheckboxColumn: false,
                              columns: const [
                                DataColumn(label: Text('Venta')),
                                DataColumn(label: Text('Nota')),
                                DataColumn(label: Text('Cliente')),
                                DataColumn(label: Text('Fecha')),
                                DataColumn(label: Text('Total')),
                                DataColumn(label: Text('Abonado')),
                                DataColumn(label: Text('Saldo')),
                                DataColumn(label: Text('Estado')),
                              ],
                              rows: filtered.map((s) {
                                final isSelected = _selectedSaleId == s.id;
                                return DataRow(
                                  selected: isSelected,
                                  color: WidgetStateProperty.resolveWith(
                                    (states) => isSelected
                                        ? Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withOpacity(0.15)
                                        : null,
                                  ),
                                  onSelectChanged: (_) =>
                                      setState(() => _selectedSaleId = s.id),
                                  cells: [
                                    DataCell(Text(s.saleNumber,
                                        style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12))),
                                    DataCell(Text(s.folioNota ?? '—',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white70))),
                                    DataCell(Text(s.customerName ?? '—',
                                        style: const TextStyle(
                                            fontSize: 12))),
                                    DataCell(Text(
                                        dateFormat.format(s.createdAt),
                                        style: const TextStyle(
                                            fontSize: 12))),
                                    DataCell(
                                        Text(currency.format(s.total))),
                                    DataCell(Text(
                                        currency.format(s.paidAmount),
                                        style: const TextStyle(
                                            color: Colors.greenAccent))),
                                    DataCell(Text(
                                        currency.format(s.balance),
                                        style: const TextStyle(
                                            color: Colors.redAccent,
                                            fontWeight:
                                                FontWeight.bold))),
                                    DataCell(Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (s.status ==
                                                    AppConstants
                                                        .saleStatusParcial
                                                ? Colors.orange
                                                : Colors.red)
                                            .withOpacity(0.15),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                          s.status.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: s.status ==
                                                    AppConstants
                                                        .saleStatusParcial
                                                ? Colors.orangeAccent
                                                : Colors.redAccent,
                                          )),
                                    )),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 24),

            // Right: payment panel
            SizedBox(
              width: 300,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Registrar Abono',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 16),
                      if (_selectedSaleId == null)
                        const Text(
                            'Selecciona una venta de la lista',
                            style: TextStyle(color: Colors.white38),
                            textAlign: TextAlign.center)
                      else ...[
                        salesAsync.when(
                          loading: () => const SizedBox(),
                          error: (_, __) => const SizedBox(),
                          data: (sales) {
                            final sale = sales
                                .where((s) => s.id == _selectedSaleId)
                                .firstOrNull;
                            if (sale == null) return const SizedBox();
                            return Column(
                              children: [
                                _InfoRow('Venta', sale.saleNumber),
                                if (sale.folioNota != null)
                                  _InfoRow('Nota', sale.folioNota!),
                                _InfoRow('Cliente', sale.customerName ?? '—'),
                                _InfoRow('Saldo',
                                    currency.format(sale.balance),
                                    color: Colors.redAccent),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _amountCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Monto a abonar *',
                            prefixText: r'$ ',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+\.?\d{0,2}'))
                          ],
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: _payMethod,
                          decoration: const InputDecoration(
                              labelText: 'Método de pago'),
                          items: const [
                            DropdownMenuItem(
                                value: 'efectivo', child: Text('Efectivo')),
                            DropdownMenuItem(
                                value: 'transferencia',
                                child: Text('Transferencia')),
                          ],
                          onChanged: (v) =>
                              setState(() => _payMethod = v!),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _loading ? null : _registerPayment,
                          icon: _loading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : const Icon(Icons.check_circle_outline),
                          label: const Text('Registrar abono'),
                        ),
                      ],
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _InfoRow(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.65),
                    fontSize: 13,
                  )),
          Text(value,
              style: TextStyle(
                  color: color ?? Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 13)),
        ],
      ),
    );
  }
}

class _DialogRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;
  final bool mono;
  const _DialogRow(this.label, this.value,
      {this.valueColor, this.bold = false, this.mono = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.65),
                  )),
          Text(value,
              style: TextStyle(
                fontSize: 13,
                fontFamily: mono ? 'monospace' : null,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                color: valueColor ?? Theme.of(context).colorScheme.onSurface,
              )),
        ],
      ),
    );
  }
}
