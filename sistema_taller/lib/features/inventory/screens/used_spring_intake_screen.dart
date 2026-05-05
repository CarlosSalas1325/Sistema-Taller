import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/database/app_database.dart';

class UsedSpringIntakeScreen extends ConsumerStatefulWidget {
  const UsedSpringIntakeScreen({super.key});

  @override
  ConsumerState<UsedSpringIntakeScreen> createState() =>
      _UsedSpringIntakeScreenState();
}

class _UsedSpringIntakeScreenState
    extends ConsumerState<UsedSpringIntakeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();
  final _diameterCtrl = TextEditingController();
  final _coilDiameterCtrl = TextEditingController();
  final _loadKgCtrl = TextEditingController();
  final _purchasePriceCtrl = TextEditingController(text: '0.00');
  final _salePriceCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  String _position = 'ambas';
  bool _loading = false;

  @override
  void dispose() {
    _descCtrl.dispose();
    _lengthCtrl.dispose();
    _diameterCtrl.dispose();
    _coilDiameterCtrl.dispose();
    _loadKgCtrl.dispose();
    _purchasePriceCtrl.dispose();
    _salePriceCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<String> _generateUsedCode(AppDatabase db) async {
    final now = DateTime.now();
    final prefix =
        'US-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    final allProducts = await db.select(db.products).get();
    final existing = allProducts.where((p) => p.code.startsWith('$prefix-')).toList();

    int maxSerial = 0;
    for (final p in existing) {
      final parts = p.code.split('-');
      if (parts.length == 3) {
        final n = int.tryParse(parts[2]);
        if (n != null && n > maxSerial) maxSerial = n;
      }
    }
    return '$prefix-${(maxSerial + 1).toString().padLeft(3, '0')}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    final authState = ref.read(authProvider);
    final userId = authState.currentUser?.id;
    if (userId == null) return;

    try {
      // Find or confirm "Muelles" category
      final allCats = await db.select(db.categories).get();
      final muelles = allCats
          .where((c) => c.name.toLowerCase().contains('muelle'))
          .firstOrNull;
      if (muelles == null) {
        throw Exception(
            'Categoría "Muelles" no encontrada. Crea la categoría primero.');
      }

      final code = await _generateUsedCode(db);
      final qty = int.parse(_qtyCtrl.text);

      // Insert product
      final productId = await db.into(db.products).insert(
            ProductsCompanion(
              code: Value(code),
              name: Value(_descCtrl.text.trim()),
              categoryId: Value(muelles.id),
              purchasePrice:
                  Value(double.tryParse(_purchasePriceCtrl.text) ?? 0.0),
              salePrice: Value(double.parse(_salePriceCtrl.text)),
              stock: Value(qty),
              minStock: const Value(1),
              unit: const Value('pza'),
              condition: const Value('usado'),
              isActive: const Value(true),
            ),
          );

      // Insert spring measurements
      await db.into(db.springMeasurements).insert(
            SpringMeasurementsCompanion(
              productId: Value(productId),
              lengthMm: Value(double.parse(_lengthCtrl.text)),
              diameterMm: Value(double.parse(_diameterCtrl.text)),
              coilDiameterMm: Value(_coilDiameterCtrl.text.isNotEmpty
                  ? double.tryParse(_coilDiameterCtrl.text)
                  : null),
              loadKg: Value(_loadKgCtrl.text.isNotEmpty
                  ? double.tryParse(_loadKgCtrl.text)
                  : null),
              position: Value(_position),
            ),
          );

      // Insert inventory movement
      await db.into(db.inventoryMovements).insert(
            InventoryMovementsCompanion(
              productId: Value(productId),
              type: const Value('entrada'),
              qty: Value(qty),
              prevStock: const Value(0),
              newStock: Value(qty),
              userId: Value(userId),
              notes: const Value('Entrada muelle usado'),
            ),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Muelle registrado con código: $code')),
        );
        context.go('/inventory');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ingreso Muelle Usado'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/inventory'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Info banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.orange.withOpacity(0.4), width: 1),
                    ),
                    child: const Row(children: [
                      Icon(Icons.info_outline,
                          color: Colors.orange, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'El código se genera automáticamente (US-YYYYMMDD-NNN). '
                          'La categoría se asigna a "Muelles" de forma automática.',
                          style:
                              TextStyle(fontSize: 12, color: Colors.orange),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 24),

                  // ── Descripción y precios ────────────────────────────
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Datos del muelle',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _descCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Descripción *',
                              prefixIcon:
                                  Icon(Icons.inventory_2_outlined),
                              hintText:
                                  'Ej: Muelle trasero Toyota Hilux usado',
                            ),
                            validator: (v) =>
                                (v == null || v.isEmpty) ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _purchasePriceCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Precio compra',
                                  prefixText: r'$ ',
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,2}'))
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _salePriceCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Precio venta *',
                                  prefixText: r'$ ',
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,2}'))
                                ],
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Requerido'
                                    : null,
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: 160,
                            child: TextFormField(
                              controller: _qtyCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Cantidad *',
                                prefixIcon: Icon(Icons.numbers),
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Requerido';
                                }
                                final n = int.tryParse(v);
                                if (n == null || n < 1) {
                                  return 'Mín. 1';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Medidas ──────────────────────────────────────────
                  Card(
                    color: const Color(0xFF1A1A2E),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(
                          color: Colors.deepOrangeAccent, width: 1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.straighten,
                                color: Colors.deepOrangeAccent, size: 20),
                            const SizedBox(width: 8),
                            Text('Medidas del muelle',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                        color: Colors.deepOrangeAccent)),
                          ]),
                          const SizedBox(height: 20),
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _lengthCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Largo (mm) *',
                                  prefixIcon: Icon(Icons.height),
                                  suffixText: 'mm',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,1}'))
                                ],
                                validator: (v) =>
                                    (v == null || v.isEmpty) ? 'Requerido' : null,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _diameterCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Diámetro exterior (mm) *',
                                  prefixIcon:
                                      Icon(Icons.radio_button_unchecked),
                                  suffixText: 'mm',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,1}'))
                                ],
                                validator: (v) =>
                                    (v == null || v.isEmpty) ? 'Requerido' : null,
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _coilDiameterCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Diámetro espira (mm)',
                                  suffixText: 'mm',
                                  helperText: 'Opcional',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,1}'))
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _loadKgCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Carga máx. (kg)',
                                  suffixText: 'kg',
                                  helperText: 'Opcional',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,1}'))
                                ],
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          Row(children: [
                            const Text('Posición:',
                                style: TextStyle(color: Colors.white70)),
                            const SizedBox(width: 16),
                            ChoiceChip(
                              label: const Text('Delantera'),
                              selected: _position == 'delantera',
                              onSelected: (_) =>
                                  setState(() => _position = 'delantera'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Trasera'),
                              selected: _position == 'trasera',
                              onSelected: (_) =>
                                  setState(() => _position = 'trasera'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Ambas'),
                              selected: _position == 'ambas',
                              onSelected: (_) =>
                                  setState(() => _position = 'ambas'),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => context.go('/inventory'),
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
                            : const Icon(Icons.add_circle_outline),
                        label: const Text('Registrar Muelle Usado'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.black,
                        ),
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
