import 'package:material_ui/material_ui.dart';

/// Couleurs proposées dans le cahier des charges (section Design).
abstract final class ImtidadColors {
  static const emerald = Color(0xFF0B5D4B);
  static const gold = Color(0xFFC9A227);
  static const lightGold = Color(0xFFE9C46A);
  static const ivory = Color(0xFFF7F4EC);
}

ThemeData buildLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ImtidadColors.emerald,
    primary: ImtidadColors.emerald,
    secondary: ImtidadColors.gold,
    surface: ImtidadColors.ivory,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: ImtidadColors.ivory,
    appBarTheme: const AppBarTheme(
      backgroundColor: ImtidadColors.emerald,
      foregroundColor: ImtidadColors.gold,
      centerTitle: true,
    ),
    cardTheme: const CardThemeData(color: Colors.white),
  );
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ImtidadColors.emerald,
    brightness: Brightness.dark,
    secondary: ImtidadColors.lightGold,
  );
  return ThemeData(
    colorScheme: scheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF06392E),
      foregroundColor: ImtidadColors.lightGold,
      centerTitle: true,
    ),
  );
}
