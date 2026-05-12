import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'app_database.dart';
import 'dart:convert';

Future<void> seedDatabase(AppDatabase db) async {
  // Always try to expand the vehicle catalog (safe, no duplicates)
  await _seedVehicleCatalogIfMissing(db);

  // Only seed the rest if users table is empty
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

  // ─── Marcas de vehículos (ya insertadas por _seedVehicleCatalogIfMissing) ──
  final brandIds = <String, int>{};
  for (final b in await db.select(db.vehicleBrands).get()) {
    brandIds[b.name] = b.id;
  }

  // ─── Modelos de vehículos (ya insertados por _seedVehicleCatalogIfMissing) ─
  final modelIds = <String, int>{};
  for (final m in await db.select(db.vehicleModels).get()) {
    final brand = brandIds.entries.firstWhere((e) => e.value == m.brandId, orElse: () => const MapEntry('', 0));
    modelIds['${brand.key} ${m.name}'] = m.id;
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
    (code: 'MUE-001', lengthIn: 12.60, diameterIn: 2.17, coilDiameterIn: 0.55, loadKg: 450.0, position: 'delantera'),
    (code: 'MUE-002', lengthIn: 10.94, diameterIn: 1.85, coilDiameterIn: 0.47, loadKg: 370.0, position: 'trasera'),
    (code: 'MUE-003', lengthIn: 12.13, diameterIn: 2.05, coilDiameterIn: 0.51, loadKg: 420.0, position: 'delantera'),
    (code: 'MUE-004', lengthIn: 10.43, diameterIn: 1.77, coilDiameterIn: 0.43, loadKg: 355.0, position: 'trasera'),
    (code: 'MUE-005', lengthIn: 15.16, diameterIn: 2.83, coilDiameterIn: 0.71, loadKg: 720.0, position: 'delantera'),
  ];
  for (final sm in springMeasureData) {
    final pid = productIds[sm.code];
    if (pid != null) {
      await db.into(db.springMeasurements).insert(
            SpringMeasurementsCompanion.insert(
              productId: pid,
              lengthIn: sm.lengthIn,
              diameterIn: Value(sm.diameterIn),
              coilDiameterIn: Value(sm.coilDiameterIn),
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

/// Inserts the full vehicle catalog (brands + models) for missing entries only.
/// Safe to call on existing DBs — uses name-based deduplication.
Future<void> _seedVehicleCatalogIfMissing(AppDatabase db) async {
  // ── Full catalog ──────────────────────────────────────────────────────
  final catalog = <({
    String brand,
    String name,
    int yearFrom,
    int yearTo,
    String engine
  })>[
    // Toyota
    (brand: 'Toyota', name: 'Corolla', yearFrom: 2003, yearTo: 2023, engine: '1.8L'),
    (brand: 'Toyota', name: 'Hilux', yearFrom: 2005, yearTo: 2024, engine: '2.7L / 3.0D'),
    (brand: 'Toyota', name: 'Yaris', yearFrom: 2006, yearTo: 2024, engine: '1.3L / 1.5L'),
    (brand: 'Toyota', name: 'RAV4', yearFrom: 2000, yearTo: 2024, engine: '2.0L / 2.5L'),
    (brand: 'Toyota', name: 'Fortuner', yearFrom: 2005, yearTo: 2024, engine: '2.7L / 2.8D'),
    (brand: 'Toyota', name: 'Camry', yearFrom: 2002, yearTo: 2024, engine: '2.5L / 3.5L V6'),
    // Honda
    (brand: 'Honda', name: 'Civic', yearFrom: 2001, yearTo: 2024, engine: '1.5T / 1.8L'),
    (brand: 'Honda', name: 'CR-V', yearFrom: 2002, yearTo: 2024, engine: '2.0L / 1.5T'),
    (brand: 'Honda', name: 'Fit / Jazz', yearFrom: 2001, yearTo: 2021, engine: '1.2L / 1.5L'),
    (brand: 'Honda', name: 'Accord', yearFrom: 2003, yearTo: 2024, engine: '1.5T / 2.0T'),
    (brand: 'Honda', name: 'HR-V', yearFrom: 2015, yearTo: 2024, engine: '1.8L / 1.5T'),
    (brand: 'Honda', name: 'City', yearFrom: 2003, yearTo: 2024, engine: '1.5L'),
    // Nissan
    (brand: 'Nissan', name: 'Sentra', yearFrom: 2000, yearTo: 2023, engine: '1.8L / 2.0L'),
    (brand: 'Nissan', name: 'Versa', yearFrom: 2007, yearTo: 2024, engine: '1.6L'),
    (brand: 'Nissan', name: 'Altima', yearFrom: 2002, yearTo: 2023, engine: '2.5L / 3.5L'),
    (brand: 'Nissan', name: 'Frontier', yearFrom: 2003, yearTo: 2024, engine: '2.5D / 4.0L'),
    (brand: 'Nissan', name: 'Kicks', yearFrom: 2016, yearTo: 2024, engine: '1.6L'),
    (brand: 'Nissan', name: 'X-Trail', yearFrom: 2001, yearTo: 2024, engine: '2.0L / 2.5L'),
    (brand: 'Nissan', name: 'Tsuru', yearFrom: 1992, yearTo: 2017, engine: '1.6L'),
    // Chevrolet
    (brand: 'Chevrolet', name: 'Silverado', yearFrom: 2000, yearTo: 2024, engine: '5.3L V8'),
    (brand: 'Chevrolet', name: 'Aveo', yearFrom: 2004, yearTo: 2020, engine: '1.4L / 1.6L'),
    (brand: 'Chevrolet', name: 'Spark', yearFrom: 2005, yearTo: 2024, engine: '1.0L / 1.2L'),
    (brand: 'Chevrolet', name: 'Trax', yearFrom: 2012, yearTo: 2024, engine: '1.4T / 1.8L'),
    (brand: 'Chevrolet', name: 'S10 / Colorado', yearFrom: 2000, yearTo: 2024, engine: '2.5L / 2.8D'),
    (brand: 'Chevrolet', name: 'Equinox', yearFrom: 2005, yearTo: 2024, engine: '1.5T / 2.0T'),
    // Ford
    (brand: 'Ford', name: 'F-150', yearFrom: 2000, yearTo: 2024, engine: '3.5L V6 / 5.0L'),
    (brand: 'Ford', name: 'Ranger', yearFrom: 2000, yearTo: 2024, engine: '2.3L / 3.2D'),
    (brand: 'Ford', name: 'Explorer', yearFrom: 2000, yearTo: 2024, engine: '3.5L V6 / 2.3T'),
    (brand: 'Ford', name: 'EcoSport', yearFrom: 2003, yearTo: 2022, engine: '1.5L / 2.0L'),
    (brand: 'Ford', name: 'Escape / Kuga', yearFrom: 2000, yearTo: 2024, engine: '1.5T / 2.0T'),
    (brand: 'Ford', name: 'Focus', yearFrom: 2000, yearTo: 2019, engine: '2.0L'),
    // Volkswagen
    (brand: 'Volkswagen', name: 'Jetta', yearFrom: 2000, yearTo: 2024, engine: '2.0L / 1.4T'),
    (brand: 'Volkswagen', name: 'Golf', yearFrom: 2000, yearTo: 2024, engine: '2.0T / 1.4T'),
    (brand: 'Volkswagen', name: 'Polo', yearFrom: 2002, yearTo: 2024, engine: '1.2T / 1.6L'),
    (brand: 'Volkswagen', name: 'Tiguan', yearFrom: 2007, yearTo: 2024, engine: '1.4T / 2.0T'),
    (brand: 'Volkswagen', name: 'Vento', yearFrom: 2011, yearTo: 2022, engine: '1.6L'),
    (brand: 'Volkswagen', name: 'Amarok', yearFrom: 2010, yearTo: 2024, engine: '2.0D TDI / 3.0D'),
    // Kia
    (brand: 'Kia', name: 'Rio', yearFrom: 2001, yearTo: 2024, engine: '1.2L / 1.4L'),
    (brand: 'Kia', name: 'Sportage', yearFrom: 2000, yearTo: 2024, engine: '2.0L / 1.6T'),
    (brand: 'Kia', name: 'Sorento', yearFrom: 2003, yearTo: 2024, engine: '2.4L / 2.2D'),
    (brand: 'Kia', name: 'Soul', yearFrom: 2008, yearTo: 2024, engine: '1.6L / 2.0L'),
    (brand: 'Kia', name: 'Seltos', yearFrom: 2019, yearTo: 2024, engine: '1.6T / 2.0L'),
    (brand: 'Kia', name: 'Picanto', yearFrom: 2004, yearTo: 2024, engine: '1.0L / 1.2L'),
    // Hyundai
    (brand: 'Hyundai', name: 'Elantra', yearFrom: 2001, yearTo: 2024, engine: '1.8L / 2.0L'),
    (brand: 'Hyundai', name: 'Tucson', yearFrom: 2004, yearTo: 2024, engine: '2.0L / 1.6T'),
    (brand: 'Hyundai', name: 'Santa Fe', yearFrom: 2001, yearTo: 2024, engine: '2.4L / 2.2D'),
    (brand: 'Hyundai', name: 'Accent', yearFrom: 2000, yearTo: 2024, engine: '1.4L / 1.6L'),
    (brand: 'Hyundai', name: 'Creta / IX35', yearFrom: 2010, yearTo: 2024, engine: '1.6L / 2.0L'),
    (brand: 'Hyundai', name: 'i10 / Grand i10', yearFrom: 2007, yearTo: 2024, engine: '1.0L / 1.2L'),
    // Mazda
    (brand: 'Mazda', name: 'Mazda2', yearFrom: 2007, yearTo: 2024, engine: '1.3L / 1.5L'),
    (brand: 'Mazda', name: 'Mazda3', yearFrom: 2003, yearTo: 2024, engine: '2.0L / 2.5L'),
    (brand: 'Mazda', name: 'Mazda6', yearFrom: 2002, yearTo: 2023, engine: '2.5L'),
    (brand: 'Mazda', name: 'CX-3', yearFrom: 2015, yearTo: 2024, engine: '2.0L'),
    (brand: 'Mazda', name: 'CX-5', yearFrom: 2012, yearTo: 2024, engine: '2.0L / 2.5L'),
    (brand: 'Mazda', name: 'BT-50', yearFrom: 2006, yearTo: 2024, engine: '3.2D / 2.2D'),
    // Dodge / RAM
    (brand: 'Dodge / RAM', name: 'RAM 1500', yearFrom: 2000, yearTo: 2024, engine: '3.6L V6 / 5.7L V8'),
    (brand: 'Dodge / RAM', name: 'RAM 700', yearFrom: 2014, yearTo: 2024, engine: '1.8L'),
    (brand: 'Dodge / RAM', name: 'Charger', yearFrom: 2006, yearTo: 2023, engine: '3.6L V6 / 5.7L V8'),
    (brand: 'Dodge / RAM', name: 'Durango', yearFrom: 2000, yearTo: 2024, engine: '3.6L V6 / 5.7L V8'),
    (brand: 'Dodge / RAM', name: 'Journey', yearFrom: 2008, yearTo: 2020, engine: '2.4L / 3.6L'),
    // Jeep
    (brand: 'Jeep', name: 'Grand Cherokee', yearFrom: 2000, yearTo: 2024, engine: '3.6L V6 / 5.7L V8'),
    (brand: 'Jeep', name: 'Cherokee', yearFrom: 2000, yearTo: 2024, engine: '2.4L / 3.2L'),
    (brand: 'Jeep', name: 'Wrangler', yearFrom: 2000, yearTo: 2024, engine: '2.0T / 3.6L V6'),
    (brand: 'Jeep', name: 'Compass', yearFrom: 2006, yearTo: 2024, engine: '2.0L / 1.4T'),
    (brand: 'Jeep', name: 'Renegade', yearFrom: 2014, yearTo: 2024, engine: '1.4T / 1.8L'),
    // Renault
    (brand: 'Renault', name: 'Logan', yearFrom: 2004, yearTo: 2024, engine: '1.6L'),
    (brand: 'Renault', name: 'Sandero', yearFrom: 2008, yearTo: 2024, engine: '1.0T / 1.6L'),
    (brand: 'Renault', name: 'Duster', yearFrom: 2010, yearTo: 2024, engine: '1.6L / 2.0L'),
    (brand: 'Renault', name: 'Kwid', yearFrom: 2016, yearTo: 2024, engine: '1.0L'),
    (brand: 'Renault', name: 'Captur', yearFrom: 2013, yearTo: 2024, engine: '1.2T / 1.6L'),
    // Mitsubishi
    (brand: 'Mitsubishi', name: 'Outlander', yearFrom: 2001, yearTo: 2024, engine: '2.4L / 2.0T'),
    (brand: 'Mitsubishi', name: 'L200 / Triton', yearFrom: 2000, yearTo: 2024, engine: '2.4D / 2.5D'),
    (brand: 'Mitsubishi', name: 'Eclipse Cross', yearFrom: 2017, yearTo: 2024, engine: '1.5T'),
    (brand: 'Mitsubishi', name: 'ASX', yearFrom: 2010, yearTo: 2024, engine: '1.6L / 2.0L'),
    (brand: 'Mitsubishi', name: 'Montero Sport', yearFrom: 2000, yearTo: 2022, engine: '3.0L V6 / 2.5D'),
    // Suzuki
    (brand: 'Suzuki', name: 'Swift', yearFrom: 2005, yearTo: 2024, engine: '1.2L / 1.4T'),
    (brand: 'Suzuki', name: 'Vitara', yearFrom: 2000, yearTo: 2024, engine: '1.4T / 1.6L'),
    (brand: 'Suzuki', name: 'Jimny', yearFrom: 2000, yearTo: 2024, engine: '1.3L / 1.5L'),
    (brand: 'Suzuki', name: 'Ertiga', yearFrom: 2012, yearTo: 2024, engine: '1.4L / 1.5L'),
    (brand: 'Suzuki', name: 'Grand Vitara', yearFrom: 2000, yearTo: 2015, engine: '2.0L / 2.4L'),
    // SEAT
    (brand: 'SEAT', name: 'Ibiza', yearFrom: 2002, yearTo: 2024, engine: '1.0T / 1.2T / 1.6L'),
    (brand: 'SEAT', name: 'León', yearFrom: 2001, yearTo: 2024, engine: '1.4T / 2.0T'),
    (brand: 'SEAT', name: 'Ateca', yearFrom: 2016, yearTo: 2024, engine: '1.0T / 1.5T / 2.0T'),
    (brand: 'SEAT', name: 'Tarraco', yearFrom: 2018, yearTo: 2024, engine: '1.5T / 2.0T'),
  ];

  // ── Load existing data ─────────────────────────────────────────────────
  final existingBrands = await db.select(db.vehicleBrands).get();
  final brandIds = <String, int>{for (final b in existingBrands) b.name: b.id};

  // Insert missing brands
  final allBrandNames = catalog.map((c) => c.brand).toSet();
  for (final brandName in allBrandNames) {
    if (!brandIds.containsKey(brandName)) {
      final id = await db
          .into(db.vehicleBrands)
          .insert(VehicleBrandsCompanion.insert(name: brandName));
      brandIds[brandName] = id;
    }
  }

  // Insert missing models (deduplicated by brandId + name)
  final existingModels = await db.select(db.vehicleModels).get();
  final existingModelKeys =
      existingModels.map((m) => '${m.brandId}:${m.name}').toSet();

  for (final entry in catalog) {
    final brandId = brandIds[entry.brand];
    if (brandId == null) continue;
    final key = '$brandId:${entry.name}';
    if (existingModelKeys.contains(key)) continue;
    await db.into(db.vehicleModels).insert(VehicleModelsCompanion.insert(
          brandId: brandId,
          name: entry.name,
          yearFrom: entry.yearFrom,
          yearTo: entry.yearTo,
          engine: Value(entry.engine),
        ));
  }
}

/// Inserta medidas de muelles para los productos del seed si la tabla está vacía.
/// Se llama también cuando la DB ya existe (para DBs actualizadas a v2).
Future<void> _seedSpringMeasurementsIfEmpty(AppDatabase db) async {
  final existing = await db.select(db.springMeasurements).get();
  if (existing.isNotEmpty) return;

  // Medidas reales aproximadas por código de producto
  final data = [
    (code: 'MUE-001', lengthIn: 12.60, diameterIn: 2.17, coilDiameterIn: 0.55, loadKg: 450.0, position: 'delantera'),
    (code: 'MUE-002', lengthIn: 10.94, diameterIn: 1.85, coilDiameterIn: 0.47, loadKg: 370.0, position: 'trasera'),
    (code: 'MUE-003', lengthIn: 12.13, diameterIn: 2.05, coilDiameterIn: 0.51, loadKg: 420.0, position: 'delantera'),
    (code: 'MUE-004', lengthIn: 10.43, diameterIn: 1.77, coilDiameterIn: 0.43, loadKg: 355.0, position: 'trasera'),
    (code: 'MUE-005', lengthIn: 15.16, diameterIn: 2.83, coilDiameterIn: 0.71, loadKg: 720.0, position: 'delantera'),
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
            lengthIn: sm.lengthIn,
            diameterIn: Value(sm.diameterIn),
            coilDiameterIn: Value(sm.coilDiameterIn),
            loadKg: Value(sm.loadKg),
            position: Value(sm.position),
          ),
        );
  }
}
