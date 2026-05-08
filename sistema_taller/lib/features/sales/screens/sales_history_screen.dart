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
                            // Datos fiscales
                            DataCell(s.ivaApplied
                                ? Tooltip(
                                    message: [
                                      if (s.fiscalRfc != null)
                                        'RFC: ${s.fiscalRfc}',
                                      if (s.fiscalEmail != null)
                                        'Correo: ${s.fiscalEmail}',
                                      if (s.fiscalRfc == null &&
                                          s.fiscalEmail == null)
                                        'Sin datos',
                                    ].join('\n'),
                                    child: Row(children: [
                                      const Icon(Icons.article_outlined,
                                          size: 13,
                                          color: Colors.orangeAccent),
                                      const SizedBox(width: 4),
                                      Text(
                                        s.fiscalRfc ?? 'Sin RFC',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.orangeAccent,
                                            fontFamily: 'monospace'),
                                      ),
                                    ]),
                                  )
                                : const Text('—',
                                    style: TextStyle(
                                        color: Colors.white24,
                                        fontSize: 12))),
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
