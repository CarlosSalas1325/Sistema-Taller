class AppConstants {
  AppConstants._();

  static const double ivaRate = 0.16;

  static const List<int> loyaltyDiscounts = [5, 10, 15, 20];

  static const String appName = 'Sistema Taller';
  static const String appVersion = '1.0.0';

  // Roles
  static const String roleAdmin = 'admin';
  static const String roleBodeguero = 'bodeguero';

  // Sale types
  static const String saleTypeContado = 'contado';
  static const String saleTypeCredito = 'credito';

  // POS types
  static const String posTypeGeneral = 'general';
  static const String posTypeLoyalty = 'lealtad';

  // Movement types
  static const String movTypeEntrada = 'entrada';
  static const String movTypeSalida = 'salida';
  static const String movTypeAjuste = 'ajuste';
  static const String movTypeVenta = 'venta';

  // Item types
  static const String itemTypeProduct = 'product';
  static const String itemTypeService = 'service';

  // Payment methods
  static const String payMethodEfectivo = 'efectivo';
  static const String payMethodTarjeta = 'tarjeta';
  static const String payMethodTransferencia = 'transferencia';

  // Sale status
  static const String saleStatusPendiente = 'pendiente';
  static const String saleStatusPagado = 'pagado';
  static const String saleStatusParcial = 'parcial';
}
