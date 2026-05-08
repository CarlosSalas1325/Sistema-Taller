import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

class ServiceFormScreen extends ConsumerStatefulWidget {
  final int? serviceId;
  const ServiceFormScreen({super.key, this.serviceId});

  @override
  ConsumerState<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends ConsumerState<ServiceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '60');
  bool _isActive = true;
  bool _loading = false;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    if (widget.serviceId != null) {
      _isEditing = true;
      _loadService();
    }
  }

  Future<void> _loadService() async {
    final db = ref.read(databaseProvider);
    final s = await (db.select(db.services)
          ..where((sv) => sv.id.equals(widget.serviceId!)))
        .getSingleOrNull();
    if (s != null && mounted) {
      setState(() {
        _codeCtrl.text = s.code;
        _nameCtrl.text = s.name;
        _descCtrl.text = s.description;
        _priceCtrl.text = s.price.toStringAsFixed(2);
        _durationCtrl.text = s.durationMinutes.toString();
        _isActive = s.isActive;
      });
    }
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

      if (widget.serviceId == null) {
        await db.into(db.services).insert(companion);
      } else {
        await (db.update(db.services)
              ..where((s) => s.id.equals(widget.serviceId!)))
            .write(companion);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_isEditing
                  ? 'Servicio actualizado'
                  : 'Servicio creado')),
        );
        context.go('/services');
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar Servicio' : 'Nuevo Servicio'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/services'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Información del servicio',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 20),

                          // Código + Nombre
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 160,
                                child: TextFormField(
                                  controller: _codeCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Código *',
                                    prefixIcon: Icon(Icons.qr_code),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.isEmpty)
                                          ? 'Requerido'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextFormField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre *',
                                    prefixIcon: Icon(Icons.build_outlined),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.isEmpty)
                                          ? 'Requerido'
                                          : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          TextFormField(
                            controller: _descCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Descripción',
                              prefixIcon: Icon(Icons.notes_outlined),
                              alignLabelWithHint: true,
                            ),
                            maxLines: 3,
                          ),
                          const SizedBox(height: 24),

                          Text('Precio y duración',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 16),

                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _priceCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Precio *',
                                    prefixText: r'$ ',
                                    prefixIcon: Icon(Icons.attach_money),
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d+\.?\d{0,2}'))
                                  ],
                                  validator: (v) =>
                                      (v == null || v.isEmpty)
                                          ? 'Requerido'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              SizedBox(
                                width: 160,
                                child: TextFormField(
                                  controller: _durationCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Duración (min)',
                                    prefixIcon: Icon(Icons.timer_outlined),
                                    suffixText: 'min',
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          SwitchListTile(
                            value: _isActive,
                            onChanged: (v) =>
                                setState(() => _isActive = v),
                            title: const Text('Servicio activo'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => context.go('/services'),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _loading ? null : _save,
                        icon: _loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_isEditing
                            ? 'Guardar cambios'
                            : 'Crear servicio'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
