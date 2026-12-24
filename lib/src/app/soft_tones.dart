import 'package:material_ui/material_ui.dart';

import '../challenges/challenges.dart' show ChallengeId, ChallengeTab;

/// Les quatre teintes douces choisies par Sarah pour les cartes défis et les
/// annonces d'événements : chaque défi garde la même teinte sur sa carte et
/// dans sa pop-up.
enum SoftTone {
  /// Vert d'eau : Al-Kahf, lecture, hifz.
  teal(
    background: Color(0xFFE0F0EC),
    art: Color(0xFF4FA3A0),
    button: [Color(0xFF26857C), Color(0xFF14635F)],
    title: Color(0xFF0F4A50),
    darkBackground: Color(0xFF1B4A50),
    darkSurface: Color(0xFF10282E),
    darkAccent: Color(0xFF63BDB8),
  ),

  /// Bleu du soir : Al-Mulk, dix dernières nuits, jours blancs.
  blue(
    background: Color(0xFFDDECF3),
    art: Color(0xFF5B9DB8),
    button: [Color(0xFF2F7595), Color(0xFF1D5470)],
    title: Color(0xFF123F57),
    darkBackground: Color(0xFF1D4259),
    darkSurface: Color(0xFF112533),
    darkAccent: Color(0xFF7FBBD6),
  ),

  /// Mauve : adhkar, Ramadan, Aïd al-Fitr.
  lilac(
    background: Color(0xFFEBE1F2),
    art: Color(0xFF9A7FB3),
    button: [Color(0xFF84629E), Color(0xFF634580)],
    title: Color(0xFF43305A),
    darkBackground: Color(0xFF43335A),
    darkSurface: Color(0xFF241C33),
    darkAccent: Color(0xFFBFA3D8),
  ),

  /// Sable doré : mois sacrés, Dhou al-Hijja, jeûnes.
  sand(
    background: Color(0xFFFAEBD6),
    art: Color(0xFFC79A55),
    button: [Color(0xFFA9761F), Color(0xFF855A12)],
    title: Color(0xFF5A3E12),
    darkBackground: Color(0xFF524126),
    darkSurface: Color(0xFF2B2316),
    darkAccent: Color(0xFFDDB673),
  );

  const SoftTone({
    required this.background,
    required this.art,
    required this.button,
    required this.title,
    required this.darkBackground,
    required this.darkSurface,
    required this.darkAccent,
  });

  /// Fond de carte, ou haut d'une pop-up, en clair.
  final Color background;

  /// Couleur du dessin et des vagues.
  final Color art;

  /// Dégradé du bouton, texte blanc lisible.
  final List<Color> button;

  /// Titre en clair ; blanc en sombre.
  final Color title;
  final Color darkBackground;
  final Color darkSurface;

  /// Icônes et vagues en sombre.
  final Color darkAccent;
}

/// Teinte de la carte et de l'annonce de [id].
SoftTone challengeTone(ChallengeId id) => switch (id) {
  ChallengeId.kahf => SoftTone.teal,
  ChallengeId.mulk || ChallengeId.laylatQadr => SoftTone.blue,
  ChallengeId.sacredTasbih ||
  ChallengeId.dhulHijja ||
  ChallengeId.arafa => SoftTone.sand,
  ChallengeId.ramadanKhatma => SoftTone.lilac,
  _ => switch (id.tab) {
    ChallengeTab.wird || ChallengeTab.hifz => SoftTone.teal,
    ChallengeTab.adhkar => SoftTone.lilac,
    ChallengeTab.siyam => SoftTone.sand,
  },
};
