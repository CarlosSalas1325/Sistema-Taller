import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const _primaryRed    = Color(0xFFCC0000);   // Rojo Barraza
  static const _darkRed       = Color(0xFF990000);   // Rojo oscuro hover
  static const _bgBlack       = Color(0xFF0D0D0D);   // Negro fondo
  static const _surfaceDark   = Color(0xFF1A1A1A);   // Negro superficie
  static const _surfaceCard   = Color(0xFF242424);   // Gris muy oscuro card
  static const _secondaryGray = Color(0xFF9E9E9E);   // Gris claro texto

  // Light theme colors
  static const _bgLight       = Color(0xFFF5F5F5);   // Fondo claro
  static const _surfaceLight  = Color(0xFFFFFFFF);   // Superficie clara
  static const _cardLight     = Color(0xFFFFFFFF);   // Card clara
  static const _borderLight   = Color(0xFFE0E0E0);   // Borde claro
  // Sidebar keeps dark in both themes for consistency
  static const _sidebarDark   = Color(0xFF1A1A1A);

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _primaryRed,
        brightness: Brightness.light,
        surface: _surfaceLight,
        onSurface: const Color(0xFF1A1A1A),
        primary: _primaryRed,
        secondary: const Color(0xFF757575),
      ),
      scaffoldBackgroundColor: _bgLight,
      cardTheme: CardThemeData(
        color: _cardLight,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _borderLight, width: 0.8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surfaceLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _primaryRed, width: 2),
        ),
        labelStyle: const TextStyle(color: Color(0xFF333333)),
        hintStyle: const TextStyle(color: Color(0xFF9E9E9E)),
        prefixIconColor: const Color(0xFF757575),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryRed,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _primaryRed),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: _sidebarDark,
        selectedIconTheme: const IconThemeData(color: _primaryRed),
        selectedLabelTextStyle: const TextStyle(color: _primaryRed, fontWeight: FontWeight.w600),
        unselectedIconTheme: const IconThemeData(color: Colors.white54),
        unselectedLabelTextStyle: const TextStyle(color: Colors.white54),
        indicatorColor: _primaryRed.withOpacity(0.25),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _surfaceLight,
        foregroundColor: Color(0xFF1A1A1A),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFF1A1A1A),
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: const DividerThemeData(color: _borderLight),
      textTheme: base.textTheme.copyWith(
        bodyMedium: const TextStyle(color: Color(0xFF1A1A1A)),
        bodySmall: const TextStyle(color: Color(0xFF1A1A1A)),
        titleLarge: const TextStyle(
            color: Color(0xFF1A1A1A), fontWeight: FontWeight.bold, fontSize: 22),
        titleMedium: const TextStyle(
            color: Color(0xFF1A1A1A), fontWeight: FontWeight.w600, fontSize: 16),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _cardLight,
        selectedColor: _primaryRed.withOpacity(0.15),
        labelStyle: const TextStyle(color: Color(0xFF1A1A1A)),
        side: const BorderSide(color: _borderLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFF0F0F0)),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return _primaryRed.withOpacity(0.10);
          }
          return _surfaceLight;
        }),
        headingTextStyle: const TextStyle(
            color: Color(0xFF1A1A1A), fontWeight: FontWeight.w600, fontSize: 13),
        dataTextStyle: const TextStyle(color: Color(0xFF1A1A1A), fontSize: 13),
        dividerThickness: 0.5,
        columnSpacing: 24,
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _primaryRed,
        brightness: Brightness.dark,
        surface: _surfaceDark,
        onSurface: Colors.white,
        primary: _primaryRed,
        secondary: _secondaryGray,
      ),
      scaffoldBackgroundColor: _bgBlack,
      cardTheme: CardThemeData(
        color: _surfaceCard,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF333333), width: 0.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surfaceDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3A3A3A)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3A3A3A)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _primaryRed, width: 2),
        ),
        labelStyle: const TextStyle(color: Colors.white60),
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIconColor: Colors.white54,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryRed,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _primaryRed),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: _surfaceDark,
        selectedIconTheme: IconThemeData(color: _primaryRed),
        selectedLabelTextStyle: TextStyle(color: _primaryRed, fontWeight: FontWeight.w600),
        unselectedIconTheme: IconThemeData(color: Colors.white54),
        unselectedLabelTextStyle: TextStyle(color: Colors.white54),
        indicatorColor: Color(0x44CC0000),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _surfaceDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF2A2A2A)),
      textTheme: base.textTheme.copyWith(
        bodyMedium: const TextStyle(color: Color(0xDEFFFFFF)),
        bodySmall: const TextStyle(color: Colors.white60),
        titleLarge: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22),
        titleMedium: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _surfaceCard,
        selectedColor: _primaryRed.withOpacity(0.3),
        labelStyle: const TextStyle(color: Colors.white70),
        side: const BorderSide(color: Color(0xFF3A3A3A)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(_surfaceDark),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return _primaryRed.withOpacity(0.18);
          }
          return _bgBlack;
        }),
        headingTextStyle: const TextStyle(
            color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 13),
        dataTextStyle: const TextStyle(color: Color(0xDEFFFFFF), fontSize: 13),
        dividerThickness: 0.5,
        columnSpacing: 24,
      ),
    );
  }
}
