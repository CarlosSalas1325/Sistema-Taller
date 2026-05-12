import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/constants/app_constants.dart';

final _categoriesProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.categories)..where((c) => c.isActive.equals(true)))
      .watch();
});

class ProductFormScreen extends ConsumerStatefulWidget {
  final int? productId;
  const ProductFormScreen({super.key, this.productId});

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _purchasePriceCtrl = TextEditingController();
  final _salePriceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '0');
  final _minStockCtrl = TextEditingController(text: '5');
  final _unitCtrl = TextEditingController(text: 'pza');

  final _applicationsCtrl = TextEditingController();

  // Spring measurement controllers
  final _lengthCtrl = TextEditingController();
  final _diameterCtrl = TextEditingController();
  final _coilDiameterCtrl = TextEditingController();
  final _loadKgCtrl = TextEditingController();
  String _springPosition = 'ambas';

  int? _selectedCategoryId;
  String? _selectedCategoryName;
  String _condition = 'nuevo'; // 'nuevo' | 'usado'
  bool _isActive = true;
  bool _loading = false;

  // ID of existing SpringMeasurement record (when editing)
  int? _existingSpringMeasurementId;

  bool get _isMuelles =>
      _selectedCategoryName?.toLowerCase().contains('muelle') ?? false;

  @override
  void initState() {
    super.initState();
    if (widget.productId != null) {
      _loadProduct();
    }
  }

  Future<void> _loadProduct() async {
    final db = ref.read(databaseProvider);
    final product = await (db.select(db.products)
          ..where((p) => p.id.equals(widget.productId!)))
        .getSingleOrNull();
    if (product != null && mounted) {
      // Load category name for Muelles check
      final cat = await (db.select(db.categories)
            ..where((c) => c.id.equals(product.categoryId)))
          .getSingleOrNull();

      // Load spring measurements if any
      final sm = await (db.select(db.springMeasurements)
            ..where((s) => s.productId.equals(product.id)))
          .getSingleOrNull();

      setState(() {
        _codeCtrl.text = product.code;
        _nameCtrl.text = product.name;
        _purchasePriceCtrl.text = product.purchasePrice.toStringAsFixed(2);
        _salePriceCtrl.text = product.salePrice.toStringAsFixed(2);
        _stockCtrl.text = product.stock.toString();
        _minStockCtrl.text = product.minStock.toString();
        _unitCtrl.text = product.unit;
        _selectedCategoryId = product.categoryId;
        _selectedCategoryName = cat?.name;
        _condition = product.condition;
        _applicationsCtrl.text = product.applications;
        _isActive = product.isActive;

        if (sm != null) {
          _existingSpringMeasurementId = sm.id;
          _lengthCtrl.text = formatInchFraction(sm.lengthIn);
          _diameterCtrl.text =
              sm.diameterIn != null ? formatInchFraction(sm.diameterIn!) : '';
          _coilDiameterCtrl.text =
              sm.coilDiameterIn != null ? formatInchFraction(sm.coilDiameterIn!) : '';
          _loadKgCtrl.text = sm.loadKg?.toStringAsFixed(1) ?? '';
          _springPosition = sm.position;
        }
      });
    }
  }

  /// Generates a unique code for used products: US-YYYYMMDD-NNN
  Future<String> _generateUsedCode(AppDatabase db) async {
    final now = DateTime.now();
    final prefix =
        'US-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    // Find the highest serial for today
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
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una categoría')),
      );
      return;
    }
    // If Muelles: only largo is required
    if (_isMuelles) {
      if (_lengthCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El Largo del muelle es requerido')),
        );
        return;
      }
    }

    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    try {
      // Auto-generate code for used products if left blank
      String code = _codeCtrl.text.trim();
      if (_condition == 'usado' && code.isEmpty) {
        code = await _generateUsedCode(db);
      }

      final companion = ProductsCompanion(
        code: Value(code),
        name: Value(_nameCtrl.text.trim()),
        categoryId: Value(_selectedCategoryId!),
        purchasePrice: Value(double.tryParse(_purchasePriceCtrl.text) ?? 0.0),
        salePrice: Value(double.parse(_salePriceCtrl.text)),
        stock: Value(int.parse(_stockCtrl.text)),
        minStock: Value(int.parse(_minStockCtrl.text)),
        unit: Value(_unitCtrl.text.trim()),
        condition: Value(_condition),
        applications: Value(_applicationsCtrl.text.trim()),
        isActive: Value(_isActive),
      );

      int productId;
      if (widget.productId == null) {
        productId = await db.into(db.products).insert(companion);
        // Record initial stock as an entrada movement
        final initialStock = int.parse(_stockCtrl.text);
        if (initialStock > 0) {
          final userId = ref.read(authProvider).currentUser?.id;
          if (userId != null) {
            await db.into(db.inventoryMovements).insert(
                  InventoryMovementsCompanion.insert(
                    productId: productId,
                    type: AppConstants.movTypeEntrada,
                    qty: initialStock,
                    prevStock: 0,
                    newStock: initialStock,
                    userId: userId,
                    notes: const Value('Stock inicial'),
                  ),
                );
          }
        }
      } else {
        await (db.update(db.products)
              ..where((p) => p.id.equals(widget.productId!)))
            .write(companion);
        productId = widget.productId!;
      }

      // Save/update spring measurements
      if (_isMuelles && _lengthCtrl.text.isNotEmpty) {
        final parsedLength = parseInchFraction(_lengthCtrl.text);
        if (parsedLength != null) {
          final smCompanion = SpringMeasurementsCompanion(
            productId: Value(productId),
            lengthIn: Value(parsedLength),
            diameterIn: Value(_diameterCtrl.text.isNotEmpty
                ? parseInchFraction(_diameterCtrl.text)
                : null),
            coilDiameterIn: Value(_coilDiameterCtrl.text.isNotEmpty
                ? parseInchFraction(_coilDiameterCtrl.text)
                : null),
            loadKg: Value(_loadKgCtrl.text.isNotEmpty
                ? double.tryParse(_loadKgCtrl.text)
                : null),
            position: Value(_springPosition),
          );

          if (_existingSpringMeasurementId != null) {
            await (db.update(db.springMeasurements)
                  ..where((s) =>
                      s.id.equals(_existingSpringMeasurementId!)))
                .write(smCompanion);
          } else {
            await db.into(db.springMeasurements).insert(smCompanion);
          }
        }
      }

      if (mounted) {
        final msg = (_condition == 'usado' && _codeCtrl.text.trim().isEmpty)
            ? 'Producto guardado (código: $code)'
            : 'Producto guardado';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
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
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _purchasePriceCtrl.dispose();
    _salePriceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _unitCtrl.dispose();
    _applicationsCtrl.dispose();
    _lengthCtrl.dispose();
    _diameterCtrl.dispose();
    _coilDiameterCtrl.dispose();
    _loadKgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(_categoriesProvider);
    final isEditing = widget.productId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Editar Producto' : 'Nuevo Producto'),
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
                  // ── Información del producto ──────────────────────────
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Información del producto',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 20),

                          // Condition selector
                          Row(
                            children: [
                                  const Text('Condición:'),
                              const SizedBox(width: 16),
                              ChoiceChip(
                                label: const Text('Nuevo'),
                                selected: _condition == 'nuevo',
                                onSelected: (_) =>
                                    setState(() => _condition = 'nuevo'),
                                selectedColor: Colors.green.withOpacity(0.3),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Usado'),
                                selected: _condition == 'usado',
                                onSelected: (_) =>
                                    setState(() => _condition = 'usado'),
                                selectedColor:
                                    Colors.orange.withOpacity(0.3),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Code + Unit
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _codeCtrl,
                                readOnly: isEditing,
                                decoration: InputDecoration(
                                  labelText: _condition == 'usado'
                                      ? 'Código (opcional)'
                                      : 'Código *',
                                  prefixIcon: const Icon(Icons.qr_code),
                                  helperText: isEditing
                                      ? 'El código no se puede modificar'
                                      : (_condition == 'usado'
                                          ? 'Se genera automáticamente si se deja vacío'
                                          : null),
                                  helperStyle: TextStyle(
                                      fontSize: 11,
                                      color: isEditing
                                          ? Theme.of(context).colorScheme.outline
                                          : Colors.orange),
                                ),
                                style: isEditing
                                    ? TextStyle(color: Theme.of(context).colorScheme.outline)
                                    : null,
                                validator: (v) {
                                  if (_condition == 'nuevo' &&
                                      !isEditing &&
                                      (v == null || v.isEmpty)) {
                                    return 'Requerido';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _unitCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Unidad',
                                  prefixIcon: Icon(Icons.category),
                                ),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del producto *',
                              prefixIcon:
                                  Icon(Icons.inventory_2_outlined),
                            ),
                            validator: (v) =>
                                (v == null || v.isEmpty) ? 'Requerido' : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _applicationsCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Aplicaciones (vehículos)',
                              prefixIcon: Icon(
                                  Icons.directions_car_outlined),
                              hintText:
                                  'Ej: Tsuru, Sentra B16, Civic 2015-2018',
                              helperText:
                                  'Separa los vehículos con coma',
                            ),
                            maxLines: 2,
                          ),
                          const SizedBox(height: 16),
                          categoriesAsync.when(
                            loading: () =>
                                const LinearProgressIndicator(),
                            error: (e, _) => Text('Error: $e'),
                            data: (cats) => DropdownButtonFormField<int>(
                              value: _selectedCategoryId,
                              decoration: const InputDecoration(
                                labelText: 'Categoría *',
                                prefixIcon: Icon(Icons.folder_outlined),
                              ),
                              items: cats
                                  .map((c) => DropdownMenuItem(
                                      value: c.id, child: Text(c.name)))
                                  .toList(),
                              onChanged: (v) {
                                final cat =
                                    cats.where((c) => c.id == v).firstOrNull;
                                setState(() {
                                  _selectedCategoryId = v;
                                  _selectedCategoryName = cat?.name;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text('Precios y stock',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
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
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _stockCtrl,
                                    readOnly: isEditing,
                                    decoration: InputDecoration(
                                      labelText: isEditing
                                          ? 'Stock actual'
                                          : 'Stock inicial',
                                      prefixIcon:
                                          const Icon(Icons.numbers),
                                    ),
                                    style: isEditing
                                        ? TextStyle(
                                            color: Theme.of(context).colorScheme.outline)
                                        : null,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter
                                          .digitsOnly
                                    ],
                                  ),
                                  if (isEditing)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          top: 4, left: 4),
                                      child: Row(children: [
                                        Icon(Icons.tune,
                                            size: 11,
                                            color: Theme.of(context).colorScheme.outline),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Usa el botón en inventario',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Theme.of(context).colorScheme.outline),
                                        ),
                                      ]),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _minStockCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Stock mínimo',
                                  prefixIcon:
                                      Icon(Icons.warning_amber_outlined),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          SwitchListTile(
                            value: _isActive,
                            onChanged: (v) =>
                                setState(() => _isActive = v),
                            title: const Text('Producto activo'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Medidas de Muelle (visible sólo si categoría = Muelles) ──
                  if (_isMuelles) ...[
                    const SizedBox(height: 16),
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
                            const SizedBox(height: 8),
                            Text(
                                'Estas medidas permiten búsqueda por compatibilidad dimensional.',
                                style: TextStyle(
                                    fontSize: 12, color: Theme.of(context).colorScheme.outline)),
                            const SizedBox(height: 20),

                            // Largo y Diámetro exterior (requeridos)
                            Row(children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _lengthCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Largo primera mitad (in) *',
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
                                  controller: _diameterCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Largo segunda mitad (in) *',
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
                            ]),
                            const SizedBox(height: 16),

                            // Diámetro espira y Carga (opcionales)
                            Row(children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _coilDiameterCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Diámetro espira (in)',
                                    suffixText: 'in',
                                    helperText: 'Opcional',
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

                            // Posición
                            Row(children: [
                              Text('Posición:',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurface)),
                              const SizedBox(width: 16),
                              ChoiceChip(
                                label: const Text('Delantera'),
                                selected: _springPosition == 'delantera',
                                onSelected: (_) => setState(
                                    () => _springPosition = 'delantera'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Trasera'),
                                selected: _springPosition == 'trasera',
                                onSelected: (_) => setState(
                                    () => _springPosition = 'trasera'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Ambas'),
                                selected: _springPosition == 'ambas',
                                onSelected: (_) => setState(
                                    () => _springPosition = 'ambas'),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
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
                            : const Icon(Icons.save_outlined),
                        label: Text(
                            isEditing ? 'Guardar cambios' : 'Crear producto'),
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
