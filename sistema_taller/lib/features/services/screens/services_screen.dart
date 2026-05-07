import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/widgets/table_scroll.dart';

final _servicesStreamProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.services).watch();
});

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  Future<void> _toggleActive(Service s) async {
    final db = ref.read(databaseProvider);
    await (db.update(db.services)..where((sv) => sv.id.equals(s.id)))
        .write(ServicesCompanion(isActive: Value(!s.isActive)));
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(_servicesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Servicios'),
        actions: [
          ElevatedButton.icon(
            onPressed: () => context.go('/services/new'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nuevo Servicio'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
              padding: const EdgeInsets.all(24),
              child: servicesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (services) {
                  if (services.isEmpty) {
                    return const Center(
                        child: Text('Sin servicios registrados',
                            style: TextStyle(color: Colors.white38)));
                  }
                  return Align(
                    alignment: Alignment.topCenter,
                    child: Card(
                      child: TableScroll(
                        table: DataTable(
                        columns: const [
                          DataColumn(label: Text('Código')),
                          DataColumn(label: Text('Nombre')),
                          DataColumn(label: Text('Descripción')),
                          DataColumn(label: Text('Precio')),
                          DataColumn(label: Text('Duración')),
                          DataColumn(label: Text('Estado')),
                          DataColumn(label: Text('Acciones')),
                        ],
                        rows: services.map((s) {
                          return DataRow(cells: [
                            DataCell(Text(s.code,
                                style: const TextStyle(
                                    fontFamily: 'monospace',
                                    color: Colors.white60,
                                    fontSize: 12))),
                            DataCell(Text(s.name)),
                            DataCell(Text(
                                s.description.isEmpty
                                    ? '—'
                                    : s.description,
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 12))),
                            DataCell(Text(
                                '\$${s.price.toStringAsFixed(2)}')),
                            DataCell(Text('${s.durationMinutes} min',
                                style: const TextStyle(fontSize: 12))),
                            DataCell(Switch(
                              value: s.isActive,
                              onChanged: (_) => _toggleActive(s),
                            )),
                            DataCell(IconButton(
                              icon: const Icon(Icons.edit_outlined,
                                  size: 18),
                              onPressed: () =>
                                  context.go('/services/edit/${s.id}'),
                            )),
                          ]);
                        }).toList(),                        ),                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
