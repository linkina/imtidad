import 'package:material_ui/material_ui.dart';

/// Teintes des annonces, une par événement, d'après l'exemple de Sarah.
enum EventTone {
  /// Al-Kahf, défis de la console.
  teal(Color(0xFFE4F4F6), Color(0xFF2FA3AE), _tealButton),

  /// Jours blancs, Chawwal.
  lilac(Color(0xFFEBE1F4), Color(0xFFA682BD), [
    Color(0xFF7F6199),
    Color(0xFF553C70),
  ]),

  /// Ramadan, dix jours de Dhou al-Hijja.
  sand(Color(0xFFF9EBDF), Color(0xFFD29D63), [
    Color(0xFFB07222),
    Color(0xFF855010),
  ]),

  /// Aïd al-Fitr, Achoura.
  aqua(Color(0xFFD7EEF3), Color(0xFF36ADBE), _tealButton),

  /// Aïd al-Adha.
  rose(Color(0xFFF9E6E9), Color(0xFFD592A0), [
    Color(0xFFA25462),
    Color(0xFF783643),
  ]),

  /// Mois sacrés.
  green(Color(0xFFE1F2E8), Color(0xFF74BD99), [
    Color(0xFF2F8660),
    Color(0xFF1C5E43),
  ]),

  /// Arafa.
  sky(Color(0xFFDCECFA), Color(0xFF86B8E3), _tealButton),

  /// Dix dernières nuits.
  violet(Color(0xFFDFD4EE), Color(0xFF6B5299), [
    Color(0xFF71538C),
    Color(0xFF4A3463),
  ]);

  const EventTone(this.background, this.art, this.button);

  static const _tealButton = [Color(0xFF237F80), Color(0xFF0F5358)];

  /// Haut de la pop-up, en clair.
  final Color background;

  /// Couleur de l'arche, des collines et des vagues.
  final Color art;

  /// Dégradé du bouton, sous un texte blanc.
  final List<Color> button;
}
