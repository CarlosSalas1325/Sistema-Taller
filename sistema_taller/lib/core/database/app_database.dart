import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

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
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'sistema_taller_db');
  }
}
