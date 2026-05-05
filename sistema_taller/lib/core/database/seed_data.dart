import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'app_database.dart';
import 'dart:convert';

Future<void> seedDatabase(AppDatabase db) async {
  // Only seed if users table is empty
  final existingUsers = await db.select(db.users).get();
  if (existingUsers.isNotEmpty) {
    // DB already has data — but seed spring measurements if missing
    await _seedSpringMeasurementsIfEmpty(db);
    return;
  }

  // ─── Usuarios ──────────────────────────────────────────────────────────
  await db.into(db.users).insert(UsersCompanion.insert(
        username: 'admin',
        passwordHash: _hashPassword('Admin123#'),
        fullName: 'Administrador',
        role: const Value('admin'),
      ));
  await db.into(db.users).insert(UsersCompanion.insert(
        username: 'bodeguero',
        passwordHash: _hashPassword('Bode123#'),
        fullName: 'Juan Pérez',
        role: const Value('bodeguero'),
      ));

  // ─── Categorías ────────────────────────────────────────────────────────
  final catIds = <String, int>{};
  for (final name in [
    'Muelles',
    'Mofles',
    'Suspensión',
    'Amortiguadores',
    'Tornillería y Accesorios'
  ]) {
    final id = await db
        .into(db.categories)
        .insert(CategoriesCompanion.insert(name: name));
    catIds[name] = id;
  }

  // ─── Marcas de vehículos ───────────────────────────────────────────────
  final brandIds = <String, int>{};
  for (final brand in ['Toyota', 'Honda', 'Nissan', 'Chevrolet', 'Ford', 'Volkswagen']) {
    final id = await db
        .into(db.vehicleBrands)
        .insert(VehicleBrandsCompanion.insert(name: brand));
    brandIds[brand] = id;
  }

  // ─── Modelos de vehículos ──────────────────────────────────────────────
  final modelIds = <String, int>{};
  final models = [
    (brand: 'Toyota', name: 'Corolla', yearFrom: 2003, yearTo: 2023, engine: '1.8L'),
    (brand: 'Toyota', name: 'Hilux', yearFrom: 2005, yearTo: 2024, engine: '2.7L / 3.0D'),
    (brand: 'Honda', name: 'Civic', yearFrom: 2001, yearTo: 2023, engine: '1.5T / 1.8L'),
    (brand: 'Honda', name: 'CR-V', yearFrom: 2002, yearTo: 2024, engine: '2.0L / 1.5T'),
    (brand: 'Nissan', name: 'Sentra', yearFrom: 2000, yearTo: 2023, engine: '1.8L / 2.0L'),
    (brand: 'Nissan', name: 'Frontier', yearFrom: 2003, yearTo: 2024, engine: '2.5D / 4.0L'),
    (brand: 'Chevrolet', name: 'Silverado', yearFrom: 2000, yearTo: 2023, engine: '5.3L V8'),
    (brand: 'Chevrolet', name: 'Aveo', yearFrom: 2004, yearTo: 2020, engine: '1.4L / 1.6L'),
    (brand: 'Ford', name: 'F-150', yearFrom: 2000, yearTo: 2024, engine: '3.5L V6 / 5.0L'),
    (brand: 'Ford', name: 'Focus', yearFrom: 2000, yearTo: 2019, engine: '2.0L'),
    (brand: 'Volkswagen', name: 'Jetta', yearFrom: 2000, yearTo: 2023, engine: '2.0L / 1.4T'),
    (brand: 'Volkswagen', name: 'Amarok', yearFrom: 2010, yearTo: 2024, engine: '2.0D TDI'),
  ];
  for (final m in models) {
    final id = await db.into(db.vehicleModels).insert(VehicleModelsCompanion.insert(
          brandId: brandIds[m.brand]!,
          name: m.name,
          yearFrom: m.yearFrom,
          yearTo: m.yearTo,
          engine: Value(m.engine),
        ));
    modelIds['${m.brand} ${m.name}'] = id;
  }

  // ─── Productos ─────────────────────────────────────────────────────────
  final productData = [
    // Muelles
    (code: 'MUE-001', name: 'Muelle delantero Toyota Corolla 2003-2019', cat: 'Muelles', purchase: 450.0, sale: 750.0, stock: 12),
    (code: 'MUE-002', name: 'Muelle trasero Toyota Corolla 2003-2019', cat: 'Muelles', purchase: 420.0, sale: 700.0, stock: 10),
    (code: 'MUE-003', name: 'Muelle delantero Nissan Sentra 2000-2019', cat: 'Muelles', purchase: 380.0, sale: 650.0, stock: 8),
    (code: 'MUE-004', name: 'Muelle trasero Honda Civic 2001-2015', cat: 'Muelles', purchase: 400.0, sale: 680.0, stock: 6),
    (code: 'MUE-005', name: 'Muelle delantero Chevrolet Silverado', cat: 'Muelles', purchase: 600.0, sale: 950.0, stock: 4),
    // Mofles
    (code: 'MOF-001', name: 'Mofle completo Honda Civic 2001-2006', cat: 'Mofles', purchase: 800.0, sale: 1350.0, stock: 5),
    (code: 'MOF-002', name: 'Mofle silenciador Toyota Corolla 2010-2019', cat: 'Mofles', purchase: 550.0, sale: 900.0, stock: 7),
    (code: 'MOF-003', name: 'Mofle trasero Nissan Sentra B15', cat: 'Mofles', purchase: 480.0, sale: 790.0, stock: 6),
    (code: 'MOF-004', name: 'Bajante de escape VW Jetta A4 2.0', cat: 'Mofles', purchase: 650.0, sale: 1050.0, stock: 3),
    (code: 'MOF-005', name: 'Colector de escape Ford F-150 5.0L', cat: 'Mofles', purchase: 1200.0, sale: 1900.0, stock: 2),
    // Suspensión
    (code: 'SUS-001', name: 'Kit bujes de suspensión Toyota Hilux', cat: 'Suspensión', purchase: 350.0, sale: 580.0, stock: 15),
    (code: 'SUS-002', name: 'Terminal de dirección Honda CR-V', cat: 'Suspensión', purchase: 280.0, sale: 480.0, stock: 12),
    (code: 'SUS-003', name: 'Rotula inferior Nissan Frontier', cat: 'Suspensión', purchase: 420.0, sale: 700.0, stock: 8),
    // Amortiguadores
    (code: 'AMO-001', name: 'Amortiguador delantero Toyota Corolla (par)', cat: 'Amortiguadores', purchase: 900.0, sale: 1500.0, stock: 6),
    (code: 'AMO-002', name: 'Amortiguador trasero Nissan Sentra (par)', cat: 'Amortiguadores', purchase: 750.0, sale: 1250.0, stock: 5),
    (code: 'AMO-003', name: 'Amortiguador delantero VW Jetta (par)', cat: 'Amortiguadores', purchase: 850.0, sale: 1400.0, stock: 4),
    // Tornillería
    (code: 'TOR-001', name: 'Kit tornillos sujeción mofle universal', cat: 'Tornillería y Accesorios', purchase: 50.0, sale: 120.0, stock: 30),
    (code: 'TOR-002', name: 'Abrazadera mofle 2" inoxidable', cat: 'Tornillería y Accesorios', purchase: 80.0, sale: 160.0, stock: 25),
    (code: 'TOR-003', name: 'Goma aislante mofle universal (pza)', cat: 'Tornillería y Accesorios', purchase: 30.0, sale: 75.0, stock: 40),
  ];

  final productIds = <String, int>{};
  for (final p in productData) {
    final id = await db.into(db.products).insert(ProductsCompanion.insert(
          code: p.code,
          name: p.name,
          categoryId: catIds[p.cat]!,
          purchasePrice: Value(p.purchase),
          salePrice: p.sale,
          stock: Value(p.stock),
          minStock: const Value(5),
        ));
    productIds[p.code] = id;
  }

  // ─── Servicios ─────────────────────────────────────────────────────────
  final servicesList = [
    (code: 'SRV-001', name: 'Instalación de muelles', desc: 'Instalación de muelles delanteros o traseros', price: 400.0, duration: 90),
    (code: 'SRV-002', name: 'Instalación de mofle', desc: 'Instalación completa de sistema de escape', price: 350.0, duration: 60),
    (code: 'SRV-003', name: 'Cambio de amortiguadores', desc: 'Cambio par delantero o trasero', price: 500.0, duration: 120),
    (code: 'SRV-004', name: 'Alineación y balanceo', desc: 'Alineación 4 ruedas + balanceo', price: 350.0, duration: 60),
    (code: 'SRV-005', name: 'Diagnóstico de suspensión', desc: 'Revisión completa del sistema de suspensión', price: 200.0, duration: 30),
  ];
  for (final s in servicesList) {
    await db.into(db.services).insert(ServicesCompanion.insert(
          code: s.code,
          name: s.name,
          description: Value(s.desc),
          price: s.price,
          durationMinutes: Value(s.duration),
        ));
  }

  // ─── Medidas de muelles ────────────────────────────────────────────────
  // Medidas reales aproximadas para pruebas de compatibilidad dimensional
  final springMeasureData = [
    (code: 'MUE-001', lengthMm: 320.0, diameterMm: 55.0, coilDiameterMm: 14.0, loadKg: 450.0, position: 'delantera'),
    (code: 'MUE-002', lengthMm: 278.0, diameterMm: 47.0, coilDiameterMm: 12.0, loadKg: 370.0, position: 'trasera'),
    (code: 'MUE-003', lengthMm: 308.0, diameterMm: 52.0, coilDiameterMm: 13.0, loadKg: 420.0, position: 'delantera'),
    (code: 'MUE-004', lengthMm: 265.0, diameterMm: 45.0, coilDiameterMm: 11.0, loadKg: 355.0, position: 'trasera'),
    (code: 'MUE-005', lengthMm: 385.0, diameterMm: 72.0, coilDiameterMm: 18.0, loadKg: 720.0, position: 'delantera'),
  ];
  for (final sm in springMeasureData) {
    final pid = productIds[sm.code];
    if (pid != null) {
      await db.into(db.springMeasurements).insert(
            SpringMeasurementsCompanion.insert(
              productId: pid,
              lengthMm: sm.lengthMm,
              diameterMm: sm.diameterMm,
              coilDiameterMm: Value(sm.coilDiameterMm),
              loadKg: Value(sm.loadKg),
              position: Value(sm.position),
            ),
          );
    }
  }

  // ─── Compatibilidad de piezas ──────────────────────────────────────────
  final compatibilities = [
    (productCode: 'MUE-001', vehicleKey: 'Toyota Corolla'),
    (productCode: 'MUE-002', vehicleKey: 'Toyota Corolla'),
    (productCode: 'MUE-003', vehicleKey: 'Nissan Sentra'),
    (productCode: 'MUE-004', vehicleKey: 'Honda Civic'),
    (productCode: 'MUE-005', vehicleKey: 'Chevrolet Silverado'),
    (productCode: 'MOF-001', vehicleKey: 'Honda Civic'),
    (productCode: 'MOF-002', vehicleKey: 'Toyota Corolla'),
    (productCode: 'MOF-003', vehicleKey: 'Nissan Sentra'),
    (productCode: 'MOF-004', vehicleKey: 'Volkswagen Jetta'),
    (productCode: 'MOF-005', vehicleKey: 'Ford F-150'),
    (productCode: 'SUS-001', vehicleKey: 'Toyota Hilux'),
    (productCode: 'SUS-002', vehicleKey: 'Honda CR-V'),
    (productCode: 'SUS-003', vehicleKey: 'Nissan Frontier'),
    (productCode: 'AMO-001', vehicleKey: 'Toyota Corolla'),
    (productCode: 'AMO-002', vehicleKey: 'Nissan Sentra'),
    (productCode: 'AMO-003', vehicleKey: 'Volkswagen Jetta'),
  ];
  for (final c in compatibilities) {
    final pid = productIds[c.productCode];
    final mid = modelIds[c.vehicleKey];
    if (pid != null && mid != null) {
      await db.into(db.partsCompatibility).insert(
            PartsCompatibilityCompanion.insert(
                productId: pid, vehicleModelId: mid),
          );
    }
  }
}

String _hashPassword(String password) {
  final bytes = utf8.encode(password);
  final digest = sha256.convert(bytes);
  return digest.toString();
}

/// Inserta medidas de muelles para los productos del seed si la tabla está vacía.
/// Se llama también cuando la DB ya existe (para DBs actualizadas a v2).
Future<void> _seedSpringMeasurementsIfEmpty(AppDatabase db) async {
  final existing = await db.select(db.springMeasurements).get();
  if (existing.isNotEmpty) return;

  // Medidas reales aproximadas por código de producto
  final data = [
    (code: 'MUE-001', lengthMm: 320.0, diameterMm: 55.0, coilDiameterMm: 14.0, loadKg: 450.0, position: 'delantera'),
    (code: 'MUE-002', lengthMm: 278.0, diameterMm: 47.0, coilDiameterMm: 12.0, loadKg: 370.0, position: 'trasera'),
    (code: 'MUE-003', lengthMm: 308.0, diameterMm: 52.0, coilDiameterMm: 13.0, loadKg: 420.0, position: 'delantera'),
    (code: 'MUE-004', lengthMm: 265.0, diameterMm: 45.0, coilDiameterMm: 11.0, loadKg: 355.0, position: 'trasera'),
    (code: 'MUE-005', lengthMm: 385.0, diameterMm: 72.0, coilDiameterMm: 18.0, loadKg: 720.0, position: 'delantera'),
  ];

  for (final sm in data) {
    final products = await (db.select(db.products)
          ..where((p) => p.code.equals(sm.code)))
        .get();
    if (products.isEmpty) continue;
    final pid = products.first.id;
    await db.into(db.springMeasurements).insert(
          SpringMeasurementsCompanion.insert(
            productId: pid,
            lengthMm: sm.lengthMm,
            diameterMm: sm.diameterMm,
            coilDiameterMm: Value(sm.coilDiameterMm),
            loadKg: Value(sm.loadKg),
            position: Value(sm.position),
          ),
        );
  }
}
