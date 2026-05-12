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

// ─── Medidas de muelles en pulgadas fraccionarias ──────────────────────────
// Formatos aceptados en entrada:
//   "23 3/4"  → 23.75    (entero + espacio + fracción)
//   "233/4"   → 23.75    (compacto sin espacio, estilo KATAI)
//   "265/16"  → 26.3125  (compacto con denominador 2 dígitos)
//   "3/4"     → 0.75     (fracción pura)
//   "23.75"   → 23.75    (decimal directo)

/// Parsea un texto fraccionario de pulgadas a double. Devuelve null si inválido.
double? parseInchFraction(String input) {
  final s = input.trim();
  if (s.isEmpty) return null;

  final plain = double.tryParse(s);
  if (plain != null) return plain;

  // "23 3/4"
  final spaceMatch = RegExp(r'^(\d+)\s+(\d+)/(\d+)$').firstMatch(s);
  if (spaceMatch != null) {
    final w = int.parse(spaceMatch.group(1)!);
    final n = int.parse(spaceMatch.group(2)!);
    final d = int.parse(spaceMatch.group(3)!);
    if (d == 0) return null;
    return w + n / d;
  }

  // "3/4" o compacto "233/4" / "265/16"
  final fracMatch = RegExp(r'^(\d+)/(\d+)$').firstMatch(s);
  if (fracMatch != null) {
    final numStr = fracMatch.group(1)!;
    final denStr = fracMatch.group(2)!;
    final den = int.parse(denStr);
    if (den == 0) return null;
    final num = int.parse(numStr);
    if (num < den) return num / den;

    // Formato compacto: separar entero + fracción por largo del denominador
    for (int split = denStr.length; split >= 1; split--) {
      if (split >= numStr.length) continue;
      final fracPart = int.parse(numStr.substring(numStr.length - split));
      if (fracPart < den) {
        final whole = int.parse(numStr.substring(0, numStr.length - split));
        return whole + fracPart / den;
      }
    }
    return num / den;
  }

  return null;
}

/// Convierte un double al número mixto fraccionario más cercano (denominadores estándar).
///   23.75   → "23 3/4"
///   26.3125 → "26 5/16"
///   0.75    → "3/4"
///   12.0    → "12"
String formatInchFraction(double v) {
  if (v < 0) return v.toStringAsFixed(3);
  const dens = [2, 4, 8, 16, 32];
  final whole = v.truncate();
  final frac = v - whole;
  if (frac < 1e-6) return '$whole';
  for (final den in dens) {
    final num = (frac * den).round();
    if (num == 0) return '$whole';
    if (num == den) return '${whole + 1}';
    if ((num / den - frac).abs() < 1e-5) {
      final g = _inchGcd(num, den);
      final fracStr = '${num ~/ g}/${den ~/ g}';
      return whole == 0 ? fracStr : '$whole $fracStr';
    }
  }
  return v.toStringAsFixed(3);
}

int _inchGcd(int a, int b) => b == 0 ? a : _inchGcd(b, a % b);
