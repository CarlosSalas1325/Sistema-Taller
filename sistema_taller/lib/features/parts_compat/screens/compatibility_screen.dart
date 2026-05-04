import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

final _brandsProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.vehicleBrands)
        ..orderBy([(b) => OrderingTerm.asc(b.name)]))
      .watch();
});

final _selectedBrandProvider = StateProvider<int?>((ref) => null);

final _modelsForBrandProvider = StreamProvider.autoDispose((ref) {
  final brandId = ref.watch(_selectedBrandProvider);
  if (brandId == null) return Stream.value(<VehicleModel>[]);
  final db = ref.watch(databaseProvider);
  return (db.select(db.vehicleModels)
        ..where((m) => m.brandId.equals(brandId))
        ..orderBy([(m) => OrderingTerm.asc(m.name)]))
      .watch();
});

final _selectedModelProvider = StateProvider<int?>((ref) => null);

final _compatiblePartsProvider = FutureProvider.autoDispose((ref) async {
  final modelId = ref.watch(_selectedModelProvider);
  if (modelId == null) return <(Product, String)>[];
  final db = ref.watch(databaseProvider);
  final rows = await (db.select(db.partsCompatibility)
        ..where((c) => c.vehicleModelId.equals(modelId)))
      .join([
    innerJoin(
        db.products, db.products.id.equalsExp(db.partsCompatibility.productId))
  ]).get();
  return rows
      .map((r) => (
            r.readTable(db.products),
            r.readTable(db.partsCompatibility).notes,
          ))
      .toList();
});

class CompatibilityScreen extends ConsumerWidget {
  const CompatibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brandsAsync = ref.watch(_brandsProvider);
    final selectedBrand = ref.watch(_selectedBrandProvider);
    final modelsAsync = ref.watch(_modelsForBrandProvider);
    final selectedModel = ref.watch(_selectedModelProvider);
    final partsAsync = ref.watch(_compatiblePartsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compatibilidad de Piezas'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: vehicle selector
            SizedBox(
              width: 280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Buscar por vehículo',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Marca',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.white60)),
                          const SizedBox(height: 6),
                          brandsAsync.when(
                            loading: () =>
                                const LinearProgressIndicator(),
                            error: (e, _) => Text('Error: $e'),
                            data: (brands) =>
                                DropdownButtonFormField<int>(
                              value: selectedBrand,
                              hint: const Text('Selecciona marca'),
                              decoration: const InputDecoration(isDense: true),
                              items: brands
                                  .map((b) => DropdownMenuItem(
                                      value: b.id, child: Text(b.name)))
                                  .toList(),
                              onChanged: (v) {
                                ref
                                    .read(_selectedBrandProvider.notifier)
                                    .state = v;
                                ref
                                    .read(_selectedModelProvider.notifier)
                                    .state = null;
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text('Modelo',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.white60)),
                          const SizedBox(height: 6),
                          modelsAsync.when(
                            loading: () =>
                                const LinearProgressIndicator(),
                            error: (e, _) => Text('Error: $e'),
                            data: (models) =>
                                DropdownButtonFormField<int>(
                              value: selectedModel,
                              hint: const Text('Selecciona modelo'),
                              decoration: const InputDecoration(isDense: true),
                              items: models
                                  .map((m) => DropdownMenuItem(
                                      value: m.id,
                                      child: Text(
                                          '${m.name} (${m.yearFrom}-${m.yearTo})')))
                                  .toList(),
                              onChanged: (v) =>
                                  ref
                                      .read(
                                          _selectedModelProvider.notifier)
                                      .state = v,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (selectedModel != null) ...[
                    const SizedBox(height: 16),
                    modelsAsync.when(
                      loading: () => const SizedBox(),
                      error: (_, __) => const SizedBox(),
                      data: (models) {
                        final model = models
                            .where((m) => m.id == selectedModel)
                            .firstOrNull;
                        if (model == null) return const SizedBox();
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text('Vehículo seleccionado',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white54)),
                                const SizedBox(height: 4),
                                Text(
                                  brandsAsync
                                          .valueOrNull
                                          ?.where((b) =>
                                              b.id == selectedBrand)
                                          .firstOrNull
                                          ?.name ??
                                      '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15),
                                ),
                                Text(model.name,
                                    style: const TextStyle(
                                        color: Colors.white70)),
                                Text(
                                    '${model.yearFrom} - ${model.yearTo}',
                                    style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12)),
                                if (model.engine.isNotEmpty)
                                  Text('Motor: ${model.engine}',
                                      style: const TextStyle(
                                          color: Colors.white38,
                                          fontSize: 12)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 24),

            // Right: compatible parts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Piezas compatibles',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  if (selectedModel == null)
                    Expanded(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.car_repair,
                                color: Colors.white24, size: 64),
                            SizedBox(height: 16),
                            Text(
                                'Selecciona marca y modelo para ver piezas compatibles',
                                style: TextStyle(color: Colors.white38),
                                textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: partsAsync.when(
                        loading: () => const Center(
                            child: CircularProgressIndicator()),
                        error: (e, _) =>
                            Center(child: Text('Error: $e')),
                        data: (parts) {
                          if (parts.isEmpty) {
                            return const Center(
                              child: Text(
                                  'No hay piezas registradas para este vehículo',
                                  style:
                                      TextStyle(color: Colors.white38)),
                            );
                          }
                          return Card(
                            child: SingleChildScrollView(
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Código')),
                                  DataColumn(label: Text('Nombre')),
                                  DataColumn(label: Text('Precio')),
                                  DataColumn(label: Text('Stock')),
                                  DataColumn(label: Text('Notas')),
                                ],
                                rows: parts.map((p) {
                                  final product = p.$1;
                                  final notes = p.$2;
                                  final isLow =
                                      product.stock <= product.minStock;
                                  return DataRow(cells: [
                                    DataCell(Text(product.code,
                                        style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                            color: Colors.white60))),
                                    DataCell(Text(product.name)),
                                    DataCell(Text(
                                        '\$${product.salePrice.toStringAsFixed(2)}')),
                                    DataCell(Text(
                                      '${product.stock} ${product.unit}',
                                      style: TextStyle(
                                          color: isLow
                                              ? Colors.orangeAccent
                                              : Colors.white),
                                    )),
                                    DataCell(Text(
                                        notes.isEmpty ? '—' : notes,
                                        style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12))),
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
          ],
        ),
      ),
    );
  }
}
