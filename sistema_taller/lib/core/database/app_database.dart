import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

// ─── Tables ────────────────────────────────────────────────────────────────

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text().withLength(min: 3, max: 50).unique()();
  TextColumn get passwordHash => text()();
  TextColumn get fullName => text().withLength(min: 1, max: 100)();
  TextColumn get role => text().withDefault(const Constant('bodeguero'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 50).unique()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  IntColumn get categoryId =>
      integer().references(Categories, #id)();
  RealColumn get purchasePrice => real().withDefault(const Constant(0.0))();
  RealColumn get salePrice => real()();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  IntColumn get minStock => integer().withDefault(const Constant(5))();
  TextColumn get unit => text().withDefault(const Constant('pza'))();
  // 'nuevo' | 'usado'
  TextColumn get condition => text().withDefault(const Constant('nuevo'))();
  // Vehículos compatibles en texto libre, ej: "Tsuru, Civic 2015-2018"
  TextColumn get applications => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class VehicleBrands extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100).unique()();
}

class VehicleModels extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get brandId => integer().references(VehicleBrands, #id)();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get yearFrom => integer()();
  IntColumn get yearTo => integer()();
  TextColumn get engine => text().withDefault(const Constant(''))();
}

class PartsCompatibility extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get vehicleModelId => integer().references(VehicleModels, #id)();
  TextColumn get notes => text().withDefault(const Constant(''))();
  // true = compatibilidad determinada por coincidencia de medidas
  BoolColumn get isMeasurementMatch =>
      boolean().withDefault(const Constant(false))();
}

// Medidas físicas de una muelle (producto tipo Muelles)
class SpringMeasurements extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  RealColumn get lengthIn => real()(); // largo en pulgadas
  RealColumn get diameterIn => real().nullable()(); // diámetro exterior en pulgadas (opcional)
  RealColumn get coilDiameterIn =>
      real().nullable()(); // diámetro del alambre (opcional)
  RealColumn get loadKg => real().nullable()(); // carga en kg (opcional)
  TextColumn get position =>
      text().withDefault(const Constant('ambas'))(); // delantera|trasera|ambas
  TextColumn get notes => text().withDefault(const Constant(''))();
}

// Especificaciones de muelle requeridas por un modelo de vehículo
class VehicleSpringSpecs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleModelId => integer().references(VehicleModels, #id)();
  TextColumn get position =>
      text().withDefault(const Constant('ambas'))(); // delantera|trasera|ambas
  RealColumn get lengthIn => real()();
  RealColumn get diameterIn => real().nullable()();
  RealColumn get coilDiameterIn => real().nullable()();
  RealColumn get loadKg => real().nullable()();
  // Tolerancia en % para coincidencia de medidas (ej: 5 = ±5%)
  RealColumn get tolerancePct => real().withDefault(const Constant(5.0))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

class Services extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 50).unique()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  RealColumn get price => real()();
  IntColumn get durationMinutes =>
      integer().withDefault(const Constant(60))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class Sales extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get saleNumber => text().unique()();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get saleType =>
      text().withDefault(const Constant('contado'))(); // contado|credito
  TextColumn get posType =>
      text().withDefault(const Constant('general'))(); // general|lealtad
  RealColumn get discountPct => real().withDefault(const Constant(0.0))();
  RealColumn get subtotal => real().withDefault(const Constant(0.0))();
  RealColumn get discountAmount => real().withDefault(const Constant(0.0))();
  BoolColumn get ivaApplied => boolean().withDefault(const Constant(false))();
  RealColumn get ivaAmount => real().withDefault(const Constant(0.0))();
  RealColumn get total => real().withDefault(const Constant(0.0))();
  RealColumn get paidAmount => real().withDefault(const Constant(0.0))();
  RealColumn get balance => real().withDefault(const Constant(0.0))();
  TextColumn get status =>
      text().withDefault(const Constant('pendiente'))(); // pendiente|pagado|parcial
  TextColumn get customerName => text().nullable()();
  TextColumn get folioNota => text().nullable()();
  // Datos para factura (cuando se aplica IVA)
  TextColumn get fiscalRfc => text().nullable()();
  TextColumn get fiscalEmail => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class SaleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get saleId => integer().references(Sales, #id)();
  TextColumn get itemType =>
      text().withDefault(const Constant('product'))(); // product|service
  IntColumn get productId => integer().nullable()();
  IntColumn get serviceId => integer().nullable()();
  IntColumn get qty => integer().withDefault(const Constant(1))();
  RealColumn get unitPrice => real()();
  RealColumn get discountPct => real().withDefault(const Constant(0.0))();
  RealColumn get subtotal => real()();
}

class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get saleId => integer().references(Sales, #id)();
  TextColumn get method =>
      text().withDefault(const Constant('efectivo'))(); // efectivo|tarjeta|transferencia
  RealColumn get amount => real()();
  IntColumn get userId => integer().references(Users, #id)();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class InventoryMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get type => text()(); // entrada|salida|ajuste|venta
  IntColumn get qty => integer()(); // positive = entrada, negative = salida
  IntColumn get prevStock => integer()();
  IntColumn get newStock => integer()();
  IntColumn get referenceId => integer().nullable()(); // sale_id or purchase_order_id
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class PurchaseOrders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get orderNumber => text().unique()();
  TextColumn get supplierName => text().withDefault(const Constant(''))();
  IntColumn get userId => integer().references(Users, #id)();
  RealColumn get totalCost => real().withDefault(const Constant(0.0))();
  TextColumn get status =>
      text().withDefault(const Constant('completado'))(); // pendiente|completado
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

class PurchaseOrderItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer().references(PurchaseOrders, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get qtyReceived => integer()();
  RealColumn get unitCost => real().withDefault(const Constant(0.0))();
}

// ─── Database ──────────────────────────────────────────────────────────────

@DriftDatabase(tables: [
  Users,
  Categories,
  Products,
  VehicleBrands,
  VehicleModels,
  PartsCompatibility,
  SpringMeasurements,
  VehicleSpringSpecs,
  Services,
  Sales,
  SaleItems,
  Payments,
  InventoryMovements,
  PurchaseOrders,
  PurchaseOrderItems,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v2: condición de producto + tablas de medidas
            await m.addColumn(
                products, products.condition);
            await m.createTable(springMeasurements);
            await m.createTable(vehicleSpringSpecs);
            await m.addColumn(
                partsCompatibility, partsCompatibility.isMeasurementMatch);
          }
          if (from < 3) {
            // v3: nombre del cliente en ventas
            await m.addColumn(sales, sales.customerName);
          }
          if (from < 4) {
            // v4: folio de nota física
            await m.addColumn(sales, sales.folioNota);
          }
          if (from < 5) {
            // v5: aplicaciones de vehículo en texto libre
            await m.addColumn(products, products.applications);
          }
          if (from < 6) {
            // v6: datos fiscales para facturación
            await m.addColumn(sales, sales.fiscalRfc);
            await m.addColumn(sales, sales.fiscalEmail);
          }
          if (from < 7) {
            // v7: medidas de muelles cambiadas de mm a pulgadas (drop+recreate)
            await m.drop(springMeasurements);
            await m.createTable(springMeasurements);
            await m.drop(vehicleSpringSpecs);
            await m.createTable(vehicleSpringSpecs);
          }
          if (from < 8) {
            // v8: diameterIn pasa a ser opcional (nullable)
            await m.drop(springMeasurements);
            await m.createTable(springMeasurements);
            await m.drop(vehicleSpringSpecs);
            await m.createTable(vehicleSpringSpecs);
          }        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'sistema_taller_db');
  }

  // ─── Vehicle Brands CRUD ───────────────────────────────────────────────

  Stream<List<VehicleBrand>> watchAllBrands() =>
      (select(vehicleBrands)..orderBy([(b) => OrderingTerm.asc(b.name)]))
          .watch();

  Future<int> insertBrand(String name) async {
    final trimmed = name.trim();
    final existing = await (select(vehicleBrands)
          ..where((b) => b.name.lower().equals(trimmed.toLowerCase())))
        .getSingleOrNull();
    if (existing != null) {
      throw Exception('Ya existe una marca llamada "${existing.name}"');
    }
    return into(vehicleBrands)
        .insert(VehicleBrandsCompanion.insert(name: trimmed));
  }

  Future<void> updateBrand(int id, String name) async {
    final trimmed = name.trim();
    final existing = await (select(vehicleBrands)
          ..where((b) =>
              b.name.lower().equals(trimmed.toLowerCase()) &
              b.id.equals(id).not()))
        .getSingleOrNull();
    if (existing != null) {
      throw Exception('Ya existe una marca llamada "${existing.name}"');
    }
    await (update(vehicleBrands)..where((b) => b.id.equals(id))).write(
      VehicleBrandsCompanion(name: Value(trimmed)),
    );
  }

  Future<int> deleteBrand(int id) =>
      (delete(vehicleBrands)..where((b) => b.id.equals(id))).go();

  Future<int> countModelsForBrand(int brandId) async {
    final count = countAll();
    final query = selectOnly(vehicleModels)
      ..addColumns([count])
      ..where(vehicleModels.brandId.equals(brandId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ─── Vehicle Models CRUD ───────────────────────────────────────────────

  Stream<List<VehicleModel>> watchModelsForBrand(int brandId) =>
      (select(vehicleModels)
            ..where((m) => m.brandId.equals(brandId))
            ..orderBy([(m) => OrderingTerm.asc(m.name)]))
          .watch();

  Future<int> insertVehicleModel({
    required int brandId,
    required String name,
    required int yearFrom,
    required int yearTo,
    String engine = '',
  }) =>
      into(vehicleModels).insert(VehicleModelsCompanion.insert(
        brandId: brandId,
        name: name,
        yearFrom: yearFrom,
        yearTo: yearTo,
        engine: Value(engine),
      ));

  Future<void> updateVehicleModel({
    required int id,
    required int brandId,
    required String name,
    required int yearFrom,
    required int yearTo,
    String engine = '',
  }) =>
      (update(vehicleModels)..where((m) => m.id.equals(id))).write(
        VehicleModelsCompanion(
          brandId: Value(brandId),
          name: Value(name),
          yearFrom: Value(yearFrom),
          yearTo: Value(yearTo),
          engine: Value(engine),
        ),
      );

  Future<int> deleteVehicleModel(int id) =>
      (delete(vehicleModels)..where((m) => m.id.equals(id))).go();

  Future<int> countCompatibilitiesForModel(int modelId) async {
    final count = countAll();
    final query = selectOnly(partsCompatibility)
      ..addColumns([count])
      ..where(partsCompatibility.vehicleModelId.equals(modelId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ─── Parts Compatibility CRUD ──────────────────────────────────────────

  /// Returns all [Product]s linked to [modelId] via PartsCompatibility.
  Stream<List<Product>> watchProductsForModel(int modelId) {
    final query = select(products).join([
      innerJoin(partsCompatibility,
          partsCompatibility.productId.equalsExp(products.id)),
    ])
      ..where(partsCompatibility.vehicleModelId.equals(modelId))
      ..orderBy([OrderingTerm.asc(products.name)]);
    return query.watch().map((rows) => rows.map((r) => r.readTable(products)).toList());
  }

  /// Returns all active products whose name or code contains [query].
  Future<List<Product>> searchProducts(String query) {
    final q = '%${query.trim()}%';
    return (select(products)
          ..where((p) =>
              p.isActive.equals(true) &
              (p.name.like(q) | p.code.like(q)))
          ..orderBy([(p) => OrderingTerm.asc(p.name)])
          ..limit(50))
        .get();
  }

  Future<void> addCompatibility(int productId, int modelId) async {
    final existing = await (select(partsCompatibility)
          ..where((c) =>
              c.productId.equals(productId) &
              c.vehicleModelId.equals(modelId)))
        .getSingleOrNull();
    if (existing != null) return; // already linked
    await into(partsCompatibility).insert(
      PartsCompatibilityCompanion.insert(
          productId: productId, vehicleModelId: modelId),
    );
  }

  Future<void> removeCompatibility(int productId, int modelId) async {
    await (delete(partsCompatibility)
          ..where((c) =>
              c.productId.equals(productId) &
              c.vehicleModelId.equals(modelId)))
        .go();
  }
}
