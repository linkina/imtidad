import 'package:material_ui/material_ui.dart';

/// Couleurs proposées dans le cahier des charges (section Design).
abstract final class ImtidadColors {
  static const emerald = Color(0xFF0B5D4B);
  static const gold = Color(0xFFC9A227);
  static const lightGold = Color(0xFFE9C46A);

  /// Or foncé des boutons et cartes à texte blanc (contraste lisible).
  static const deepGold = Color(0xFF9A7712);
  static const ivory = Color(0xFFF7F4EC);
}

/// Une couleur par section (palette A « couleurs profondes », choisie par
/// Sarah). L'émeraude et l'or restent l'identité générale.
abstract final class SectionColors {
  static const wird = Color(0xFF0B5D4B);
  static const hifz = Color(0xFF2E6DA4);
  static const adhkar = Color(0xFF7B4F9D);
  static const siyam = Color(0xFFC0603A);
  static const coran = Color(0xFF14705C);
  static const challenges = Color(0xFFC9A227);
  static const prayers = Color(0xFF1E3A5F);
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
