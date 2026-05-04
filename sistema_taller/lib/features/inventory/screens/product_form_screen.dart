import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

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
  int? _selectedCategoryId;
  bool _isActive = true;
  bool _loading = false;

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
      setState(() {
        _codeCtrl.text = product.code;
        _nameCtrl.text = product.name;
        _purchasePriceCtrl.text = product.purchasePrice.toStringAsFixed(2);
        _salePriceCtrl.text = product.salePrice.toStringAsFixed(2);
        _stockCtrl.text = product.stock.toString();
        _minStockCtrl.text = product.minStock.toString();
        _unitCtrl.text = product.unit;
        _selectedCategoryId = product.categoryId;
        _isActive = product.isActive;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una categoría')),
      );
      return;
    }
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    try {
      final companion = ProductsCompanion(
        code: Value(_codeCtrl.text.trim()),
        name: Value(_nameCtrl.text.trim()),
        categoryId: Value(_selectedCategoryId!),
        purchasePrice: Value(double.parse(_purchasePriceCtrl.text)),
        salePrice: Value(double.parse(_salePriceCtrl.text)),
        stock: Value(int.parse(_stockCtrl.text)),
        minStock: Value(int.parse(_minStockCtrl.text)),
        unit: Value(_unitCtrl.text.trim()),
        isActive: Value(_isActive),
      );

      if (widget.productId == null) {
        await db.into(db.products).insert(companion);
      } else {
        await (db.update(db.products)
              ..where((p) => p.id.equals(widget.productId!)))
            .write(companion);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Producto guardado')),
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
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _purchasePriceCtrl.dispose();
    _salePriceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _unitCtrl.dispose();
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
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Información del producto',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 20),
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _codeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Código *',
                                  prefixIcon: Icon(Icons.qr_code),
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Requerido'
                                    : null,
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
                              prefixIcon: Icon(Icons.inventory_2_outlined),
                            ),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Requerido'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          categoriesAsync.when(
                            loading: () => const LinearProgressIndicator(),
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
                              onChanged: (v) =>
                                  setState(() => _selectedCategoryId = v),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text('Precios y stock',
                              style: Theme.of(context).textTheme.titleMedium),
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
                          Row(children: [
                            Expanded(
                              child: TextFormField(
                                controller: _stockCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Stock inicial',
                                  prefixIcon: Icon(Icons.numbers),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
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
                            onChanged: (v) => setState(() => _isActive = v),
                            title: const Text('Producto activo'),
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
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(isEditing ? 'Guardar cambios' : 'Crear producto'),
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
