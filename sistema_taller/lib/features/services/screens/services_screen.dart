import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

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
  bool _showForm = false;
  Service? _editing;

  void _openForm([Service? service]) {
    setState(() {
      _editing = service;
      _showForm = true;
    });
  }

  void _closeForm() => setState(() {
        _showForm = false;
        _editing = null;
      });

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
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nuevo Servicio'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: servicesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (services) {
                  if (services.isEmpty) {
                    return Center(
                        child: Text('Sin servicios registrados',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withOpacity(0.6))));
                  }
                  return Card(
                    child: SingleChildScrollView(
                      child: DataTable(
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
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.8),
                                    ))),
                            DataCell(Text(s.name)),
                            DataCell(Text(
                                s.description.isEmpty
                                    ? '—'
                                    : s.description,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.8),
                                    ))),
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
                              onPressed: () => _openForm(s),
                            )),
                          ]);
                        }).toList(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (_showForm)
            _ServiceFormPanel(
              service: _editing,
              onClose: _closeForm,
            ),
        ],
      ),
    );
  }
}

class _ServiceFormPanel extends ConsumerStatefulWidget {
  final Service? service;
  final VoidCallback onClose;
  const _ServiceFormPanel({this.service, required this.onClose});

  @override
  ConsumerState<_ServiceFormPanel> createState() =>
      _ServiceFormPanelState();
}

class _ServiceFormPanelState extends ConsumerState<_ServiceFormPanel> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _durationCtrl;
  bool _isActive = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final s = widget.service;
    _codeCtrl = TextEditingController(text: s?.code ?? '');
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _descCtrl = TextEditingController(text: s?.description ?? '');
    _priceCtrl =
        TextEditingController(text: s?.price.toStringAsFixed(2) ?? '');
    _durationCtrl =
        TextEditingController(text: s?.durationMinutes.toString() ?? '60');
    _isActive = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    try {
      final companion = ServicesCompanion(
        code: Value(_codeCtrl.text.trim()),
        name: Value(_nameCtrl.text.trim()),
        description: Value(_descCtrl.text.trim()),
        price: Value(double.parse(_priceCtrl.text)),
        durationMinutes: Value(int.parse(_durationCtrl.text)),
        isActive: Value(_isActive),
      );
      if (widget.service == null) {
        await db.into(db.services).insert(companion);
      } else {
        await (db.update(db.services)
              ..where((s) => s.id.equals(widget.service!.id)))
            .write(companion);
      }
      widget.onClose();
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
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Colors.white12)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    widget.service == null
                        ? 'Nuevo Servicio'
                        : 'Editar Servicio',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: widget.onClose,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _codeCtrl,
                decoration: const InputDecoration(labelText: 'Código *'),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre *'),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                decoration:
                    const InputDecoration(labelText: 'Descripción'),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                decoration: const InputDecoration(
                    labelText: 'Precio *', prefixText: r'$ '),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+\.?\d{0,2}'))
                ],
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _durationCtrl,
                decoration: const InputDecoration(
                    labelText: 'Duración (min)'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
                title: const Text('Activo', style: TextStyle(fontSize: 13)),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _loading ? null : _save,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: Text(widget.service == null
                    ? 'Crear servicio'
                    : 'Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
