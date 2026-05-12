import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' hide Column, Table;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/widgets/table_scroll.dart';
import '../../../core/constants/app_constants.dart';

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

// ── By-application provider ───────────────────────────────────────────────

final _appSearchQueryProvider = StateProvider<String>((ref) => '');

final _appSearchResultsProvider =
    FutureProvider.autoDispose<List<Product>>((ref) async {
  final query = ref.watch(_appSearchQueryProvider).trim();
  if (query.isEmpty) return [];
  final db = ref.watch(databaseProvider);
  return (db.select(db.products)
        ..where((p) =>
            p.applications.like('%$query%') & p.isActive.equals(true))
        ..orderBy([(p) => OrderingTerm.asc(p.name)]))
      .get();
});

// ── By-measurements providers ──────────────────────────────────────────────

class _MeasurementQuery {
  final double lengthIn;
  final double? diameterIn; // opcional
  final double tolerancePct;
  const _MeasurementQuery(this.lengthIn, this.diameterIn, this.tolerancePct);
}

final _measurementQueryProvider =
    StateProvider<_MeasurementQuery?>((ref) => null);

typedef _SpringResult = ({
  Product product,
  SpringMeasurement measurement,
  String? vehicleNames,
});

final _springsByMeasurementProvider =
    FutureProvider.autoDispose<List<_SpringResult>>((ref) async {
  final query = ref.watch(_measurementQueryProvider);
  if (query == null) return [];
  final db = ref.watch(databaseProvider);

  // Fetch all spring measurements + products
  final rows = await (db.select(db.springMeasurements)).join([
    innerJoin(db.products,
        db.products.id.equalsExp(db.springMeasurements.productId)),
  ]).get();

  final tol = query.tolerancePct / 100.0;
  final results = <_SpringResult>[];

  for (final row in rows) {
    final sm = row.readTable(db.springMeasurements);
    final product = row.readTable(db.products);

    final lenOk =
        (sm.lengthIn - query.lengthIn).abs() / query.lengthIn <= tol;
    // Si se ingresó diámetro, filtrar también; si no, solo por largo
    final diaOk = query.diameterIn == null ||
        sm.diameterIn == null ||
        (sm.diameterIn! - query.diameterIn!).abs() / query.diameterIn! <= tol;

    if (lenOk && diaOk) {
      // Fetch vehicle names for this product
      final compatRows = await (db.select(db.partsCompatibility)
            ..where((c) => c.productId.equals(product.id)))
          .join([
        innerJoin(db.vehicleModels,
            db.vehicleModels.id.equalsExp(db.partsCompatibility.vehicleModelId)),
        innerJoin(db.vehicleBrands,
            db.vehicleBrands.id.equalsExp(db.vehicleModels.brandId)),
      ]).get();

      final vehicleNames = compatRows.isEmpty
          ? null
          : compatRows
              .map((r) =>
                  '${r.readTable(db.vehicleBrands).name} ${r.readTable(db.vehicleModels).name}')
              .toSet()
              .join(', ');

      results.add((
        product: product,
        measurement: sm,
        vehicleNames: vehicleNames,
      ));
    }
  }
  return results;
});

// ── Screen ──────────────────────────────────────────────────────────────────

class CompatibilityScreen extends ConsumerStatefulWidget {
  const CompatibilityScreen({super.key});

  @override
  ConsumerState<CompatibilityScreen> createState() =>
      _CompatibilityScreenState();
}

class _CompatibilityScreenState extends ConsumerState<CompatibilityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Measurements tab state
  final _lengthCtrl = TextEditingController();
  final _diameterCtrl = TextEditingController();
  double _tolerancePct = 5.0;

  // Application tab state
  final _appSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _lengthCtrl.dispose();
    _diameterCtrl.dispose();
    _appSearchCtrl.dispose();
    super.dispose();
  }

  void _searchByMeasurements() {
    final length = parseInchFraction(_lengthCtrl.text);
    final diameter = _diameterCtrl.text.trim().isEmpty
        ? null
        : parseInchFraction(_diameterCtrl.text);
    if (length == null || length <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un Largo válido (ej: 23 3/4 o 233/4)')),
      );
      return;
    }
    ref.read(_measurementQueryProvider.notifier).state =
        _MeasurementQuery(length, diameter, _tolerancePct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compatibilidad de Piezas'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.search), text: 'Por Aplicación'),
            Tab(icon: Icon(Icons.directions_car_outlined), text: 'Por Vehículo'),
            Tab(icon: Icon(Icons.straighten), text: 'Por Medidas'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ApplicationTab(searchCtrl: _appSearchCtrl),
          _VehicleTab(),
          _MeasurementsTab(
            lengthCtrl: _lengthCtrl,
            diameterCtrl: _diameterCtrl,
            tolerancePct: _tolerancePct,
            onToleranceChanged: (v) => setState(() => _tolerancePct = v),
            onSearch: _searchByMeasurements,
          ),
        ],
      ),
    );
  }
}

// ── Tab 1: Por Vehículo ──────────────────────────────────────────────────────

class _VehicleTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brandsAsync = ref.watch(_brandsProvider);
    final selectedBrand = ref.watch(_selectedBrandProvider);
    final modelsAsync = ref.watch(_modelsForBrandProvider);
    final selectedModel = ref.watch(_selectedModelProvider);
    final partsAsync = ref.watch(_compatiblePartsProvider);

    return Padding(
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
                        Text('Marca',
                            style: TextStyle(
                                fontSize: 12, color: Theme.of(context).colorScheme.outline)),
                        const SizedBox(height: 6),
                        brandsAsync.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text('Error: $e'),
                          data: (brands) => DropdownButtonFormField<int>(
                            value: selectedBrand,
                            hint: const Text('Selecciona marca'),
                            decoration:
                                const InputDecoration(isDense: true),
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
                        Text('Modelo',
                            style: TextStyle(
                                fontSize: 12, color: Theme.of(context).colorScheme.outline)),
                        const SizedBox(height: 6),
                        modelsAsync.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text('Error: $e'),
                          data: (models) => DropdownButtonFormField<int>(
                            value: selectedModel,
                            hint: const Text('Selecciona modelo'),
                            decoration:
                                const InputDecoration(isDense: true),
                            items: models
                                .map((m) => DropdownMenuItem(
                                    value: m.id,
                                    child: Text(
                                        '${m.name} (${m.yearFrom}-${m.yearTo})')))
                                .toList(),
                            onChanged: (v) => ref
                                .read(_selectedModelProvider.notifier)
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Vehículo seleccionado',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context).colorScheme.outline)),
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
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurface)),
                              Text(
                                  '${model.yearFrom} - ${model.yearTo}',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.outline,
                                      fontSize: 12)),
                              if (model.engine.isNotEmpty)
                                Text('Motor: ${model.engine}',
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.outline,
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
                              color: Colors.black26, size: 64),
                          SizedBox(height: 16),
                          Text(
                              'Selecciona marca y modelo para ver piezas compatibles',
                              style: TextStyle(color: Colors.grey),
                              textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: partsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) =>
                          Center(child: Text('Error: $e')),
                      data: (parts) {
                        if (parts.isEmpty) {
                          return const Center(
                            child: Text(
                                'No hay piezas registradas para este vehículo',
                                style:
                                    TextStyle(color: Colors.grey)),
                          );
                        }
                        return Card(
                          child: TableScroll(
                            table: DataTable(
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
                                      style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 12,
                                          color: Theme.of(context).colorScheme.outline))),
                                  DataCell(Text(product.name)),
                                  DataCell(Text(
                                      '\$${product.salePrice.toStringAsFixed(2)}')),
                                  DataCell(Text(
                                    '${product.stock} ${product.unit}',
                                    style: TextStyle(
                                        color: isLow
                                            ? Colors.orangeAccent
                                            : Theme.of(context).colorScheme.onSurface),
                                  )),
                                  DataCell(Text(
                                      notes.isEmpty ? '—' : notes,
                                      style: TextStyle(
                                          color: Theme.of(context).colorScheme.outline,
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
    );
  }
}

// ── Tab 2: Por Medidas ───────────────────────────────────────────────────────

class _MeasurementsTab extends ConsumerWidget {
  final TextEditingController lengthCtrl;
  final TextEditingController diameterCtrl;
  final double tolerancePct;
  final ValueChanged<double> onToleranceChanged;
  final VoidCallback onSearch;

  const _MeasurementsTab({
    required this.lengthCtrl,
    required this.diameterCtrl,
    required this.tolerancePct,
    required this.onToleranceChanged,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(_springsByMeasurementProvider);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search panel
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Buscar por medidas',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: lengthCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Largo 1 (in) *',
                          prefixIcon: Icon(Icons.height),
                          suffixText: 'in',
                          hintText: 'Ej: 23 3/4 o 233/4',
                          helperText: ' ',
                        ),
                        keyboardType: TextInputType.text,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[\d\s/.]'))
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: diameterCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Largo 2 (in)',
                          prefixIcon: Icon(Icons.radio_button_unchecked),
                          suffixText: 'in',
                          hintText: 'Ej: 265/16',
                          helperText: 'Opcional',
                        ),
                        keyboardType: TextInputType.text,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[\d\s/.]'))
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    // Tolerance slider
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tolerancia: ${tolerancePct.toStringAsFixed(0)}%',
                            style: TextStyle(
                                fontSize: 12, color: Theme.of(context).colorScheme.outline),
                          ),
                          Slider(
                            value: tolerancePct,
                            min: 1,
                            max: 20,
                            divisions: 19,
                            label: '${tolerancePct.toStringAsFixed(0)}%',
                            onChanged: onToleranceChanged,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: onSearch,
                      icon: const Icon(Icons.search),
                      label: const Text('Buscar'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Results
          Expanded(
            child: resultsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (results) {
                if (ref.watch(_measurementQueryProvider) == null) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.straighten,
                            color: Colors.black26, size: 64),
                        SizedBox(height: 16),
                        Text(
                            'Ingresa Largo y Diámetro para buscar muelles compatibles',
                            style: TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center),
                      ],
                    ),
                  );
                }
                if (results.isEmpty) {
                  return const Center(
                    child: Text(
                        'No se encontraron muelles con esas medidas',
                        style: TextStyle(color: Colors.grey)),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${results.length} resultado(s)',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.outline, fontSize: 13)),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Card(
                        child: TableScroll(
                          table: DataTable(
                            columns: const [
                              DataColumn(label: Text('Código')),
                              DataColumn(label: Text('Descripción')),
                              DataColumn(
                                  label: Text('Largo\n(in)'),
                                  numeric: true),
                              DataColumn(
                                  label: Text('Diámetro\n(in)'),
                                  numeric: true),
                              DataColumn(
                                  label: Text('Stock'), numeric: true),
                              DataColumn(label: Text('Precio')),
                              DataColumn(label: Text('Vehículos compat.')),
                            ],
                            rows: results.map((r) {
                              final p = r.product;
                              final sm = r.measurement;
                              final isLow = p.stock <= p.minStock;
                              return DataRow(cells: [
                                DataCell(Row(children: [
                                  Text(p.code,
                                      style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 12,
                                          color: Theme.of(context).colorScheme.outline)),
                                  if (p.condition == 'usado') ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.orange.withOpacity(0.2),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                        border: Border.all(
                                            color: Colors.orange,
                                            width: 0.5),
                                      ),
                                      child: const Text('US',
                                          style: TextStyle(
                                              fontSize: 9,
                                              color: Colors.orange,
                                              fontWeight:
                                                  FontWeight.bold)),
                                    ),
                                  ],
                                ])),
                                DataCell(Text(p.name,
                                    style: const TextStyle(fontSize: 13))),
                                DataCell(Text(
                                    formatInchFraction(sm.lengthIn),
                                    style: const TextStyle(
                                        fontFamily: 'monospace'))),
                                DataCell(Text(
                                    sm.diameterIn != null
                                        ? formatInchFraction(sm.diameterIn!)
                                        : '—',
                                    style: const TextStyle(
                                        fontFamily: 'monospace'))),
                                DataCell(Text(
                                  '${p.stock} ${p.unit}',
                                  style: TextStyle(
                                      color: isLow
                                          ? Colors.orangeAccent
                                          : Theme.of(context).colorScheme.onSurface),
                                )),
                                DataCell(Text(
                                    '\$${p.salePrice.toStringAsFixed(2)}')),
                                DataCell(Text(
                                    r.vehicleNames ?? '—',
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.outline,
                                        fontSize: 12))),
                              ]);
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tab 0: Por Aplicación ────────────────────────────────────────────────────

class _ApplicationTab extends ConsumerStatefulWidget {
  final TextEditingController searchCtrl;
  const _ApplicationTab({required this.searchCtrl});

  @override
  ConsumerState<_ApplicationTab> createState() => _ApplicationTabState();
}

class _ApplicationTabState extends ConsumerState<_ApplicationTab> {
  void _search() {
    ref.read(_appSearchQueryProvider.notifier).state =
        widget.searchCtrl.text.trim();
  }

  @override
  Widget build(BuildContext context) {
    final resultsAsync = ref.watch(_appSearchResultsProvider);
    final query = ref.watch(_appSearchQueryProvider);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search bar
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: widget.searchCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Buscar por vehículo',
                        prefixIcon: Icon(Icons.directions_car_outlined),
                        hintText: 'Ej: Tsuru, Civic, Sentra...',
                      ),
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    onPressed: _search,
                    icon: const Icon(Icons.search),
                    label: const Text('Buscar'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Results
          Expanded(
            child: query.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.directions_car_outlined,
                            color: Colors.black26, size: 64),
                        SizedBox(height: 16),
                        Text(
                            'Escribe el nombre del vehículo y presiona Buscar',
                            style: TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center),
                      ],
                    ),
                  )
                : resultsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Error: $e')),
                    data: (products) {
                      if (products.isEmpty) {
                        return Center(
                          child: Text(
                              'Sin resultados para "$query"',
                              style:
                                  const TextStyle(color: Colors.grey)),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${products.length} pieza(s) compatibles con "$query"',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.outline, fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: Card(
                              child: TableScroll(
                                table: DataTable(
                                  columns: const [
                                    DataColumn(label: Text('Código')),
                                    DataColumn(label: Text('Nombre')),
                                    DataColumn(label: Text('Precio')),
                                    DataColumn(label: Text('Stock')),
                                    DataColumn(
                                        label: Text('Aplicaciones')),
                                  ],
                                  rows: products.map((p) {
                                    final isLow =
                                        p.stock <= p.minStock;
                                    return DataRow(cells: [
                                      DataCell(Text(p.code,
                                          style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                              color: Theme.of(context).colorScheme.outline))),
                                      DataCell(Text(p.name)),
                                      DataCell(Text(
                                          '\$${p.salePrice.toStringAsFixed(2)}')),
                                      DataCell(Text(
                                        '${p.stock} ${p.unit}',
                                        style: TextStyle(
                                            color: isLow
                                                ? Colors.orangeAccent
                                                : Theme.of(context).colorScheme.onSurface),
                                      )),
                                      DataCell(p.applications.isEmpty
                                        ? const Text('—',
                                            style: TextStyle(
                                                color: Colors.grey))
                                        : _ApplicationsCell(
                                            p.applications)),
                                    ]);
                                  }).toList(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Applications cell: muestra hasta 2 vehículos + "+N más" con tooltip ─────

class _ApplicationsCell extends StatelessWidget {
  final String applications;
  const _ApplicationsCell(this.applications);

  @override
  Widget build(BuildContext context) {
    final vehicles = applications
        .split(',')
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toList();

    const maxVisible = 2;
    final visible = vehicles.take(maxVisible).toList();
    final extra = vehicles.length - maxVisible;

    Widget content = Wrap(
      spacing: 4,
      runSpacing: 2,
      children: [
        ...visible.map((v) => Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withOpacity(0.25),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(v,
                  style:
                      const TextStyle(fontSize: 11, color: Colors.white70)),
            )),
        if (extra > 0)
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('+$extra más',
                style: const TextStyle(
                    fontSize: 11, color: Colors.white38)),
          ),
      ],
    );

    if (vehicles.length <= maxVisible) return content;

    return Tooltip(
      message: vehicles.join('\n'),
      preferBelow: true,
      child: content,
    );
  }
}
