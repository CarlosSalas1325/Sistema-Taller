import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/database/app_database.dart';

typedef ModelSaveCallback = Future<void> Function({
  required int brandId,
  required String name,
  required int yearFrom,
  required int yearTo,
  required String engine,
});

class ModelFormDialog extends StatefulWidget {
  final int brandId;
  final String brandName;
  final VehicleModel? initialModel;
  final ModelSaveCallback onSave;

  const ModelFormDialog({
    super.key,
    required this.brandId,
    required this.brandName,
    this.initialModel,
    required this.onSave,
  });

  @override
  State<ModelFormDialog> createState() => _ModelFormDialogState();
}

class _ModelFormDialogState extends State<ModelFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _yearFromCtrl;
  late final TextEditingController _yearToCtrl;
  late final TextEditingController _engineCtrl;
  bool _saving = false;

  bool get _isEditing => widget.initialModel != null;

  @override
  void initState() {
    super.initState();
    final m = widget.initialModel;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _yearFromCtrl = TextEditingController(text: m != null ? '${m.yearFrom}' : '');
    _yearToCtrl = TextEditingController(text: m != null ? '${m.yearTo}' : '');
    _engineCtrl = TextEditingController(text: m?.engine ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _yearFromCtrl.dispose();
    _yearToCtrl.dispose();
    _engineCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        brandId: widget.brandId,
        name: _nameCtrl.text.trim(),
        yearFrom: int.parse(_yearFromCtrl.text.trim()),
        yearTo: int.parse(_yearToCtrl.text.trim()),
        engine: _engineCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Editar modelo' : 'Nuevo modelo'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Brand chip (read-only context)
              Chip(
                avatar: const Icon(Icons.directions_car, size: 16),
                label: Text(widget.brandName),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(height: 16),
              // Model name
              TextFormField(
                controller: _nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del modelo',
                  hintText: 'Ej: Corolla',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Requerido';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              // Year range
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _yearFromCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Año desde',
                        hintText: '2000',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Requerido';
                        final year = int.tryParse(v);
                        if (year == null || year < 1950 || year > 2100) {
                          return 'Año inválido';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _yearToCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Año hasta',
                        hintText: '2024',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Requerido';
                        final year = int.tryParse(v);
                        if (year == null || year < 1950 || year > 2100) {
                          return 'Año inválido';
                        }
                        final from = int.tryParse(_yearFromCtrl.text) ?? 0;
                        if (year < from) return 'Debe ser ≥ año desde';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Engine
              TextFormField(
                controller: _engineCtrl,
                decoration: const InputDecoration(
                  labelText: 'Motor (opcional)',
                  hintText: 'Ej: 1.8L / 2.0T',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_isEditing ? 'Guardar' : 'Agregar'),
        ),
      ],
    );
  }
}
