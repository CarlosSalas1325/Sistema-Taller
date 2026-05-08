import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/table_scroll.dart';

final _salesProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  final query = db.select(db.sales).join([
    leftOuterJoin(db.users, db.users.id.equalsExp(db.sales.userId)),
  ]);
  query.orderBy([OrderingTerm.desc(db.sales.createdAt)]);
  return query
      .watch()
      .map((rows) => rows
          .map((r) => (
                sale: r.readTable(db.sales),
                user: r.readTableOrNull(db.users),
              ))
          .toList());
});

class SalesHistoryScreen extends ConsumerStatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  ConsumerState<SalesHistoryScreen> createState() =>
      _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends ConsumerState<SalesHistoryScreen> {
  String _searchQuery = '';

  void _showSaleDetailsDialog(BuildContext context, dynamic sale) {
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.receipt_long_outlined,
                    color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Más información',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _DetailSectionTitle('Datos del cliente'),
                      _DetailRow(label: 'Cliente', value: sale.customerName ?? '—'),
                      _DetailRow(label: 'RFC', value: sale.fiscalRfc ?? 'Sin RFC'),
                      _DetailRow(label: 'Correo', value: sale.fiscalEmail ?? 'Sin correo'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _DetailSectionTitle('Montos'),
                      _DetailRow(label: 'Subtotal', value: currency.format(sale.subtotal)),
                      _DetailRow(label: 'Descuento', value: sale.discountAmount > 0 ? '- ${currency.format(sale.discountAmount)}' : '—'),
                      _DetailRow(label: 'IVA', value: sale.ivaApplied ? currency.format(sale.ivaAmount) : '—'),
                      _DetailRow(label: 'Total', value: currency.format(sale.total)),
                      _DetailRow(label: 'Balance', value: sale.balance > 0 ? currency.format(sale.balance) : 'Pagado'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.end,
          actions: [
            IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: Icon(Icons.close, size: 20, color: Theme.of(context).colorScheme.primary),
              splashRadius: 18,
              tooltip: 'Cerrar',
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(_salesProvider);
    final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    Color statusColor(String status) => switch (status) {
          AppConstants.saleStatusPagado => Colors.greenAccent,
          AppConstants.saleStatusParcial => Colors.orangeAccent,
          _ => Colors.redAccent,
        };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de Ventas'),
        actions: [
          ElevatedButton.icon(
            onPressed: () => context.go('/sales/pos/general'),
            icon: const Icon(Icons.person_outline, size: 18),
            label: const Text('POS General'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => context.go('/sales/pos/lealtad'),
            icon: const Icon(Icons.star_outline, size: 18),
            label: const Text('POS Lealtad'),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () => context.go('/sales/cobros'),
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Cobros Crédito'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por venta, cliente o folio...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: salesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (rows) {
                  final filtered = rows.where((r) {
                    final q = _searchQuery.toLowerCase();
                    return q.isEmpty ||
                        r.sale.saleNumber.toLowerCase().contains(q) ||
                        (r.sale.customerName ?? '').toLowerCase().contains(q) ||
                        (r.sale.folioNota ?? '').toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                        child: Text('Sin ventas registradas',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withOpacity(0.6),
                                )));
                  }

                  return Align(
                    alignment: Alignment.topCenter,
                    child: Card(
                      child: TableScroll(
                        table: DataTable(
                        columns: const [
                          DataColumn(label: Text('# Venta')),
                          DataColumn(label: Text('Nota')),
                          DataColumn(label: Text('Fecha')),
                          DataColumn(label: Text('Cliente')),
                          DataColumn(label: Text('POS')),
                          DataColumn(label: Text('Tipo')),
                          DataColumn(label: Text('Subtotal')),
                          DataColumn(label: Text('Descuento')),
                          DataColumn(label: Text('IVA')),
                          DataColumn(label: Text('Total')),
                          DataColumn(label: Text('Balance')),
                          DataColumn(label: Text('Estado')),
                          DataColumn(label: Text('Factura')),
                          DataColumn(label: Text('Usuario')),
                        ],
                        rows: filtered.map((r) {
                          final s = r.sale;
                          final sColor = statusColor(s.status);
                          return DataRow(cells: [
                            DataCell(Text(s.saleNumber,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ))),
                            DataCell(Text(s.folioNota ?? '—',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ))),
                            DataCell(Text(dateFormat.format(s.createdAt),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ))),
                            DataCell(Text(s.customerName ?? '—',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ))),
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: (s.posType == 'lealtad'
                                        ? Colors.amber
                                        : Colors.blue)
                                    .withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(s.posType.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: s.posType == 'lealtad'
                                        ? Colors.amberAccent
                                        : Colors.blueAccent,
                                  )),
                            )),
                            DataCell(Text(s.saleType,
                                style: const TextStyle(fontSize: 12))),
                            DataCell(Text(currency.format(s.subtotal),
                                style: const TextStyle(fontSize: 12))),
                            DataCell(s.discountAmount > 0
                                ? Text(
                                    '- ${currency.format(s.discountAmount)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.greenAccent))
                                : Text('—',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withOpacity(0.45),
                                        ))),
                            DataCell(s.ivaApplied
                                ? Text(currency.format(s.ivaAmount),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.orangeAccent))
                                : Text('—',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withOpacity(0.45),
                                        ))),
                            DataCell(Text(currency.format(s.total),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13))),
                            DataCell(s.balance > 0
                                ? Text(currency.format(s.balance),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.redAccent))
                                : const Text('Pagado',
                                    style: TextStyle(
                                        color: Colors.greenAccent,
                                        fontSize: 12))),
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: sColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(s.status.toUpperCase(),
                                  style: TextStyle(
                                      color: sColor, fontSize: 10)),
                            )),
                            // Más información
                            DataCell(TextButton.icon(
                              onPressed: () => _showSaleDetailsDialog(context, s),
                              icon: const Icon(Icons.info_outline, size: 16),
                              label: const Text('Más info', style: TextStyle(fontSize: 12)),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                                foregroundColor: Theme.of(context).colorScheme.primary,
                              ),
                            )),
                            DataCell(Text(r.user?.fullName ?? '—',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ))),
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

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: SelectableText(
              value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.85),
                fontWeight: FontWeight.w500,
              ),
              showCursor: true,
              cursorColor: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSectionTitle extends StatelessWidget {
  final String title;
  const _DetailSectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
