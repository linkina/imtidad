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

/// Une couleur par section, pour les icônes sur fond teinté (nouveau
/// style choisi par Sarah). L'or reste la couleur des défis et du logo.
abstract final class SectionColors {
  static const wird = Color(0xFF12A57E);
  static const hifz = Color(0xFF6366F1);
  static const adhkar = Color(0xFFA855F7);
  static const siyam = Color(0xFFF97316);
  static const coran = Color(0xFF3B82F6);
  static const bookmarks = Color(0xFFF59E0B);
  static const qibla = Color(0xFF06B6D4);
  static const challenges = Color(0xFFC9A227);
  static const prayers = Color(0xFF3B82F6);
  static const streak = Color(0xFFF59E0B);
  static const groups = Color(0xFF0EA5E9);
}

/// Couleurs du nouveau style : fond bleu nuit et cartes ardoise en sombre,
/// fond gris clair et cartes blanches en clair, vert émeraude vif.
abstract final class StyleColors {
  static const accentDark = Color(0xFF12A57E);
  static const accentLight = Color(0xFF0E9670);
  static const heroStart = Color(0xFF14C38E);
  static const heroEnd = Color(0xFF0B8F6A);

  static const darkBg = Color(0xFF0B111C);
  static const darkBar = Color(0xFF151C2A);
  static const darkCard = Color(0xFF1E2636);
  static const darkLine = Color(0xFF2C3548);
  static const darkText = Color(0xFFF1F4F9);
  static const darkMuted = Color(0xFF9AA4B8);

  static const lightBg = Color(0xFFF4F6F9);
  static const lightCard = Colors.white;
  static const lightLine = Color(0xFFE2E7EF);
  static const lightText = Color(0xFF1B2333);
  static const lightMuted = Color(0xFF667085);
}

/// Fond teinté d'une icône de section.
Color tint(Color c, Brightness b) =>
    c.withValues(alpha: b == Brightness.dark ? 0.2 : 0.13);

/// Fond des pop-up : ivoire en clair, ardoise en sombre.
Color popupSurface(Brightness b) =>
    b == Brightness.dark ? StyleColors.darkCard : const Color(0xFFFDFBF5);

/// Voile derrière une pop-up.
const _barrier = Color(0x9907131A);

ThemeData _build(Brightness b) {
  final dark = b == Brightness.dark;
  final accent = dark ? StyleColors.accentDark : StyleColors.accentLight;
  final bg = dark ? StyleColors.darkBg : StyleColors.lightBg;
  final card = dark ? StyleColors.darkCard : StyleColors.lightCard;
  final line = dark ? StyleColors.darkLine : StyleColors.lightLine;
  final text = dark ? StyleColors.darkText : StyleColors.lightText;
  final muted = dark ? StyleColors.darkMuted : StyleColors.lightMuted;
  final bar = dark ? StyleColors.darkBar : Colors.white;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: b,
        primary: accent,
        secondary: ImtidadColors.gold,
      ).copyWith(
        onPrimary: Colors.white,
        surface: bg,
        onSurface: text,
        onSurfaceVariant: muted,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: line,
        outline: line,
        outlineVariant: line,
        primaryContainer: accent.withValues(alpha: 0.18),
        onPrimaryContainer: accent,
        secondaryContainer: accent.withValues(alpha: 0.16),
        onSecondaryContainer: text,
      );
  return ThemeData(
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    dividerColor: line,
    appBarTheme: AppBarTheme(
      backgroundColor: bar,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      shape: Border(bottom: BorderSide(color: line)),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: line),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bar,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          color: s.contains(WidgetState.selected) ? accent : muted,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.normal,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: _barrier,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: popupSurface(b),
      surfaceTintColor: Colors.transparent,
      barrierColor: _barrier,
    ),
    // Calendrier et horloge : fenêtres du système, au même fond.
    datePickerTheme: DatePickerThemeData(
      backgroundColor: popupSurface(b),
      surfaceTintColor: Colors.transparent,
    ),
    timePickerTheme: TimePickerThemeData(backgroundColor: popupSurface(b)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

ThemeData buildLightTheme() => _build(Brightness.light);

ThemeData buildDarkTheme() => _build(Brightness.dark);
