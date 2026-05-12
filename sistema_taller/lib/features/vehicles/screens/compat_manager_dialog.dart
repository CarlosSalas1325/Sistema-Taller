import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

// Watches products already linked to a vehicle model
final _linkedProductsProvider =
    StreamProvider.autoDispose.family<List<Product>, int>((ref, modelId) {
  return ref.watch(databaseProvider).watchProductsForModel(modelId);
});

class CompatManagerDialog extends ConsumerStatefulWidget {
  final int modelId;
  final String modelLabel; // e.g. "Mazda – Mazda5 (2019-2019)"

  const CompatManagerDialog({
    super.key,
    required this.modelId,
    required this.modelLabel,
  });

  @override
  ConsumerState<CompatManagerDialog> createState() =>
      _CompatManagerDialogState();
}

class _CompatManagerDialogState extends ConsumerState<CompatManagerDialog> {
  final _searchCtrl = TextEditingController();
  List<Product> _searchResults = [];
  bool _searching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _searching = true);
    final db = ref.read(databaseProvider);
    final results = await db.searchProducts(query);
    if (mounted) setState(() {
      _searchResults = results;
      _searching = false;
    });
  }

  Future<void> _link(Product product) async {
    final db = ref.read(databaseProvider);
    await db.addCompatibility(product.id, widget.modelId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${product.name}" vinculado correctamente'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _unlink(Product product) async {
    final db = ref.read(databaseProvider);
    await db.removeCompatibility(product.id, widget.modelId);
  }

  @override
  Widget build(BuildContext context) {
    final linkedAsync = ref.watch(_linkedProductsProvider(widget.modelId));

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              Row(
                children: [
                  const Icon(Icons.link, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Piezas compatibles',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        Text(widget.modelLabel,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: Theme.of(context).colorScheme.outline)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Body: two columns
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // LEFT: linked products
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Vinculadas',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Expanded(
                            child: linkedAsync.when(
                              loading: () => const Center(
                                  child: CircularProgressIndicator()),
                              error: (e, _) => Text('Error: $e'),
                              data: (linked) {
                                if (linked.isEmpty) {
                                  return Center(
                                    child: Text(
                                      'Sin piezas vinculadas',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .outline),
                                    ),
                                  );
                                }
                                return ListView.separated(
                                  itemCount: linked.length,
                                  separatorBuilder: (_, __) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, i) {
                                    final p = linked[i];
                                    return ListTile(
                                      dense: true,
                                      title: Text(p.name,
                                          style: const TextStyle(
                                              fontSize: 13)),
                                      subtitle: Text(p.code,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace')),
                                      trailing: IconButton(
                                        icon: const Icon(
                                            Icons.link_off,
                                            size: 18,
                                            color: Colors.redAccent),
                                        tooltip: 'Desvincular',
                                        onPressed: () => _unlink(p),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),

                    const VerticalDivider(width: 24),

                    // RIGHT: search & add
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Agregar pieza',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: 'Buscar por nombre o código…',
                              prefixIcon: const Icon(Icons.search, size: 18),
                              suffixIcon: _searching
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      ),
                                    )
                                  : null,
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: _runSearch,
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: _searchCtrl.text.trim().isEmpty
                                ? Center(
                                    child: Text(
                                      'Escribe para buscar piezas',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .outline),
                                    ),
                                  )
                                : _searchResults.isEmpty && !_searching
                                    ? Center(
                                        child: Text(
                                          'Sin resultados',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: _searchResults.length,
                                        separatorBuilder: (_, __) =>
                                            const Divider(height: 1),
                                        itemBuilder: (context, i) {
                                          final p = _searchResults[i];
                                          final isLinked = linkedAsync
                                                  .valueOrNull
                                                  ?.any((l) =>
                                                      l.id == p.id) ??
                                              false;
                                          return ListTile(
                                            dense: true,
                                            title: Text(p.name,
                                                style: const TextStyle(
                                                    fontSize: 13)),
                                            subtitle: Text(
                                                '${p.code}  •  \$${p.salePrice.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    fontFamily: 'monospace')),
                                            trailing: isLinked
                                                ? const Chip(
                                                    label: Text('Vinculada',
                                                        style: TextStyle(
                                                            fontSize: 11)),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                  )
                                                : IconButton(
                                                    icon: const Icon(
                                                        Icons.add_link,
                                                        size: 18),
                                                    tooltip: 'Vincular',
                                                    onPressed: () =>
                                                        _link(p),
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
            ],
          ),
        ),
      ),
    );
  }
}
