import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import 'brand_form_dialog.dart';
import 'model_form_dialog.dart';
import 'compat_manager_dialog.dart';

// ── Providers ─────────────────────────────────────────────────────────────

final _allBrandsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(databaseProvider).watchAllBrands();
});

final _modelsForBrandProvider =
    StreamProvider.autoDispose.family<List<VehicleModel>, int>((ref, brandId) {
  return ref.watch(databaseProvider).watchModelsForBrand(brandId);
});

// ── Screen ────────────────────────────────────────────────────────────────

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brandsAsync = ref.watch(_allBrandsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.directions_car, size: 28),
                const SizedBox(width: 12),
                Text('Catálogo de Vehículos',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                _buildStats(brandsAsync),
              ],
            ),
            const SizedBox(height: 20),
            // Search + Add brand
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Buscar marca o modelo…',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => _showAddBrandDialog(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nueva marca'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Brand list
            Expanded(
              child: brandsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    Center(child: Text('Error: $e')),
                data: (brands) {
                  final filtered = _searchQuery.isEmpty
                      ? brands
                      : brands
                          .where((b) => b.name
                              .toLowerCase()
                              .contains(_searchQuery.toLowerCase()))
                          .toList();
                  if (filtered.isEmpty) {
                    return Center(
                      child: Text(
                        _searchQuery.isEmpty
                            ? 'No hay marcas registradas.'
                            : 'Sin resultados para "$_searchQuery".',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, i) =>
                        _BrandTile(brand: filtered[i], searchQuery: _searchQuery),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStats(AsyncValue<List<VehicleBrand>> brandsAsync) {
    return brandsAsync.maybeWhen(
      data: (brands) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '${brands.length} marcas',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }

  Future<void> _showAddBrandDialog(BuildContext context) async {
    final db = ref.read(databaseProvider);
    await showDialog<void>(
      context: context,
      builder: (_) => BrandFormDialog(
        onSave: (name) async {
          await db.insertBrand(name);
        },
      ),
    );
  }
}

// ── Brand tile with expandable models ─────────────────────────────────────

class _BrandTile extends ConsumerWidget {
  final VehicleBrand brand;
  final String searchQuery;

  const _BrandTile({required this.brand, required this.searchQuery});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modelsAsync = ref.watch(_modelsForBrandProvider(brand.id));
    final db = ref.read(databaseProvider);

    return Card(
      margin: EdgeInsets.zero,
      child: Theme(
        // Remove the divider ExpansionTile adds by default
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: const Icon(Icons.directions_car_outlined, size: 22),
          title: Text(brand.name,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              modelsAsync.maybeWhen(
                data: (models) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text('${models.length} modelos',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          )),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18),
                tooltip: 'Editar marca',
                onPressed: () => _showEditBrand(context, ref, db),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                tooltip: 'Eliminar marca',
                color: Colors.redAccent,
                onPressed: () => _confirmDeleteBrand(context, ref, db),
              ),
              // The default expand icon
              const Icon(Icons.expand_more),
            ],
          ),
          // Hide default trailing arrow since we added our own
          tilePadding: const EdgeInsets.only(left: 16, right: 4),
          childrenPadding:
              const EdgeInsets.only(left: 16, right: 16, bottom: 8),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Agregar modelo'),
                  onPressed: () => _showAddModel(context, ref, db),
                ),
              ],
            ),
            modelsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(8),
                child: LinearProgressIndicator(),
              ),
              error: (e, _) => Text('Error: $e'),
              data: (models) {
                if (models.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('Sin modelos registrados.',
                        style: Theme.of(context).textTheme.bodySmall),
                  );
                }
                final filtered = searchQuery.isEmpty
                    ? models
                    : models
                        .where((m) => m.name
                            .toLowerCase()
                            .contains(searchQuery.toLowerCase()))
                        .toList();
                return Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.5),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(2),
                    3: FixedColumnWidth(112),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                              color: Theme.of(context).dividerColor,
                              width: 1),
                        ),
                      ),
                      children: [
                        _headerCell(context, 'Modelo'),
                        _headerCell(context, 'Años'),
                        _headerCell(context, 'Motor'),
                        _headerCell(context, ''),
                      ],
                    ),
                    ...filtered.map(
                      (m) => TableRow(children: [
                        _cell(context, m.name),
                        _cell(context, '${m.yearFrom} – ${m.yearTo}'),
                        _cell(context,
                            m.engine.isNotEmpty ? m.engine : '—'),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tooltip(
                                message: 'Piezas compatibles',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(4),
                                  onTap: () => _showCompatManager(context, ref, m),
                                  child: const Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(Icons.link, size: 16, color: Colors.blueAccent),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              InkWell(
                                borderRadius: BorderRadius.circular(4),
                                onTap: () =>
                                    _showEditModel(context, ref, db, m),
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.edit_outlined, size: 16),
                                ),
                              ),
                              const SizedBox(width: 4),
                              InkWell(
                                borderRadius: BorderRadius.circular(4),
                                onTap: () =>
                                    _confirmDeleteModel(context, ref, db, m),
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.delete_outline,
                                      size: 16, color: Colors.redAccent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontWeight: FontWeight.bold)),
      );

  Widget _cell(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Text(text, style: Theme.of(context).textTheme.bodySmall),
      );

  Future<void> _showCompatManager(
      BuildContext context, WidgetRef ref, VehicleModel model) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CompatManagerDialog(
        modelId: model.id,
        modelLabel:
            '${brand.name} – ${model.name} (${model.yearFrom}-${model.yearTo})',
      ),
    );
  }

  Future<void> _showEditBrand(
      BuildContext context, WidgetRef ref, AppDatabase db) async {
    await showDialog<void>(
      context: context,
      builder: (_) => BrandFormDialog(
        initialName: brand.name,
        onSave: (name) => db.updateBrand(brand.id, name),
      ),
    );
  }

  Future<void> _confirmDeleteBrand(
      BuildContext context, WidgetRef ref, AppDatabase db) async {
    final modelCount = await db.countModelsForBrand(brand.id);
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Eliminar marca'),
        content: Text(modelCount > 0
            ? 'La marca "${brand.name}" tiene $modelCount modelo(s) asociado(s). '
                'Se eliminarán todos sus modelos. ¿Continuar?'
            : '¿Eliminar la marca "${brand.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style:
                FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      // Delete models first (SQLite foreign-key constraint)
      final models = await db.watchModelsForBrand(brand.id).first;
      for (final m in models) {
        await db.deleteVehicleModel(m.id);
      }
      await db.deleteBrand(brand.id);
    }
  }

  Future<void> _showAddModel(
      BuildContext context, WidgetRef ref, AppDatabase db) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ModelFormDialog(
        brandId: brand.id,
        brandName: brand.name,
        onSave: ({required int brandId, required String name, required int yearFrom, required int yearTo, required String engine}) =>
            db.insertVehicleModel(
                brandId: brandId,
                name: name,
                yearFrom: yearFrom,
                yearTo: yearTo,
                engine: engine),
      ),
    );
  }

  Future<void> _showEditModel(
      BuildContext context, WidgetRef ref, AppDatabase db, VehicleModel model) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ModelFormDialog(
        brandId: brand.id,
        brandName: brand.name,
        initialModel: model,
        onSave: ({required int brandId, required String name, required int yearFrom, required int yearTo, required String engine}) =>
            db.updateVehicleModel(
                id: model.id,
                brandId: brandId,
                name: name,
                yearFrom: yearFrom,
                yearTo: yearTo,
                engine: engine),
      ),
    );
  }

  Future<void> _confirmDeleteModel(
      BuildContext context, WidgetRef ref, AppDatabase db, VehicleModel model) async {
    final compatCount = await db.countCompatibilitiesForModel(model.id);
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Eliminar modelo'),
        content: Text(compatCount > 0
            ? 'El modelo "${model.name}" tiene $compatCount compatibilidad(es) asignada(s). '
                'Se eliminarán esas compatibilidades. ¿Continuar?'
            : '¿Eliminar el modelo "${model.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style:
                FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      // Delete compatibility rows first
      if (compatCount > 0) {
        final compats = await (db.select(db.partsCompatibility)
              ..where((c) => c.vehicleModelId.equals(model.id)))
            .get();
        for (final c in compats) {
          await (db.delete(db.partsCompatibility)
                ..where((pc) => pc.id.equals(c.id)))
              .go();
        }
      }
      await db.deleteVehicleModel(model.id);
    }
  }
}
