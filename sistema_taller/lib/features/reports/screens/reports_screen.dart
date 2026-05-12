import 'dart:typed_data';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/constants/app_constants.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTimeRange? _dateRange;
  bool _generating = false;

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange ??
          DateTimeRange(
              start: DateTime.now().subtract(const Duration(days: 30)),
              end: DateTime.now()),
    );
    if (picked != null) setState(() => _dateRange = picked);
  }

  Future<void> _generateSalesReport() async {
    if (_dateRange == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona un rango de fechas')));
      return;
    }
    setState(() => _generating = true);

    try {
      final db = ref.read(databaseProvider);
      final user = ref.read(authProvider).currentUser;
      final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
      final dateFormat = DateFormat('dd/MM/yyyy');

      final from = _dateRange!.start;
      final to = _dateRange!.end.add(const Duration(days: 1));

      final sales = await (db.select(db.sales)
            ..where((s) =>
                s.createdAt.isBiggerOrEqual(Variable(from)) &
                s.createdAt.isSmallerThan(Variable(to)))
            ..orderBy([(s) => OrderingTerm.asc(s.createdAt)]))
          .get();

      final totalSales = sales.length;
      final totalRevenue = sales.fold(0.0, (s, v) => s + v.total);
      final totalIva = sales.fold(0.0, (s, v) => s + v.ivaAmount);
      final totalDiscount = sales.fold(0.0, (s, v) => s + v.discountAmount);
      final pending = sales.fold(0.0, (s, v) => s + v.balance);

      final pdf = pw.Document();
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Text('Reporte de Ventas',
                style: pw.TextStyle(
                    fontSize: 22, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
              'Periodo: ${dateFormat.format(_dateRange!.start)} al ${dateFormat.format(_dateRange!.end)}',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          pw.Text(
              'Generado por: ${user?.fullName ?? '-'} - ${dateFormat.format(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey500)),
          pw.SizedBox(height: 16),

          // Summary cards
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _pdfStat('Ventas', '$totalSales'),
                _pdfStat('Ingresos', currency.format(totalRevenue)),
                _pdfStat('IVA cobrado', currency.format(totalIva)),
                _pdfStat('Descuentos', currency.format(totalDiscount)),
                _pdfStat('Saldo pendiente', currency.format(pending)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Table
          pw.Table.fromTextArray(
            headers: [
              '# Venta', 'Fecha', 'POS', 'Tipo', 'Subtotal',
              'Descuento', 'IVA', 'Total', 'Estado'
            ],
            data: sales.map((s) => [
              s.saleNumber,
              dateFormat.format(s.createdAt),
              s.posType,
              s.saleType,
              currency.format(s.subtotal),
              s.discountAmount > 0 ? currency.format(s.discountAmount) : '-',
              s.ivaApplied ? currency.format(s.ivaAmount) : '-',
              currency.format(s.total),
              s.status,
            ]).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellHeight: 22,
          ),
        ],
      ));

      await _previewPdf(pdf, 'Reporte de Ventas');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _generateStockReport() async {
    setState(() => _generating = true);
    try {
      final db = ref.read(databaseProvider);
      final user = ref.read(authProvider).currentUser;
      final currency = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
      final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

      final rows = await (db.select(db.products)..where((p) => p.isActive.equals(true)))
          .join([
            leftOuterJoin(db.categories,
                db.categories.id.equalsExp(db.products.categoryId)),
          ])
          .get();

      final pdf = pw.Document();
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Reporte de Stock',
                    style: pw.TextStyle(
                        fontSize: 22, fontWeight: pw.FontWeight.bold)),
                pw.Text('Sistema Taller',
                    style: const pw.TextStyle(fontSize: 14)),
              ],
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
              'Generado por: ${user?.fullName ?? '-'} - ${dateFormat.format(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey500)),
          pw.SizedBox(height: 16),

          pw.Table.fromTextArray(
            headers: [
              'Código', 'Nombre', 'Categoría', 'Precio Venta',
              'Stock Actual', 'Stock Mín.', 'Estado'
            ],
            data: rows.map((r) {
              final p = r.readTable(db.products);
              final cat = r.readTableOrNull(db.categories);
              final isLow = p.stock <= p.minStock;
              return [
                p.code,
                p.name,
                cat?.name ?? '-',
                currency.format(p.salePrice),
                '${p.stock} ${p.unit}',
                '${p.minStock}',
                isLow ? '! BAJO' : 'OK',
              ];
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellHeight: 22,
          ),
        ],
      ));

      await _previewPdf(pdf, 'Reporte de Stock');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _previewPdf(pw.Document pdf, String title) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => _PdfPreviewScreen(
          title: title,
          buildPdf: (_) => pdf.save(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Reportes PDF')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Generar reportes',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
                'Selecciona el tipo de reporte. Se abrirá una vista previa antes de guardar o imprimir.',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 32),
            Wrap(
              spacing: 24,
              runSpacing: 24,
              children: [
                // Sales report card
                _ReportCard(
                  icon: Icons.bar_chart,
                  iconColor: Colors.blueAccent,
                  title: 'Reporte de Ventas',
                  description:
                      'Listado de ventas por rango de fechas con totales, IVA, descuentos y estado.',
                  extra: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _pickDateRange,
                        icon: const Icon(Icons.date_range, size: 16),
                        label: Text(_dateRange == null
                            ? 'Seleccionar rango de fechas'
                            : '${dateFormat.format(_dateRange!.start)} — ${dateFormat.format(_dateRange!.end)}'),
                      ),
                    ],
                  ),
                  onGenerate: _generating ? null : _generateSalesReport,
                  isLoading: _generating,
                ),

                // Stock report card
                _ReportCard(
                  icon: Icons.inventory_2_outlined,
                  iconColor: Colors.greenAccent,
                  title: 'Reporte de Stock',
                  description:
                      'Estado actual del inventario por categoría con alertas de stock mínimo.',
                      extra: const SizedBox(height: 48),
                      onGenerate: _generating ? null : _generateStockReport,
                      isLoading: _generating,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

pw.Widget _pdfStat(String label, String value) {
  return pw.Column(
    children: [
      pw.Text(value,
          style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold, fontSize: 13)),
      pw.SizedBox(height: 2),
      pw.Text(label,
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
    ],
  );
}

class _PdfPreviewScreen extends StatelessWidget {
  final String title;
  final Future<Uint8List> Function(PdfPageFormat) buildPdf;

  const _PdfPreviewScreen({
    required this.title,
    required this.buildPdf,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfPreview(
        build: buildPdf,
        pdfFileName: '$title.pdf',
        allowPrinting: false,
        allowSharing: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        useActions: true,
        actions: [
          IconButton(
            icon: Icon(Icons.download_outlined,
                color: Theme.of(context).colorScheme.onSurface),
            tooltip: 'Descargar PDF',
            onPressed: () async {
              try {
                final bytes = await buildPdf(PdfPageFormat.a4);
                final downloadsDir = await getDownloadsDirectory();
                if (downloadsDir == null) {
                  throw Exception('No se pudo obtener la carpeta de descargas.');
                }

                final filePath = '${downloadsDir.path}/$title.pdf';
                final file = File(filePath);
                await file.writeAsBytes(bytes);

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('PDF descargado en: $filePath')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error al descargar: $e')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final Widget? extra;
  final VoidCallback? onGenerate;
  final bool isLoading;

  const _ReportCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    this.extra,
    this.onGenerate,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(description,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 13)),
            if (extra != null) extra!,
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onGenerate,
                icon: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: Text(isLoading ? 'Generando...' : 'Generar PDF'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
