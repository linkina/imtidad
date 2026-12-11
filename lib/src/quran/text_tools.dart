/// Outils de lecture du texte officiel : ils ne modifient jamais le texte
/// affiché. Ils servent seulement à compter et à chercher.
library;

final _letter = RegExp(r'\p{Lo}', unicode: true);
final _space = RegExp(r'\s');

/// Nombre de lettres de base d'un verset (sans voyelles ni signes).
/// Sert à estimer les hasanat, à titre de motivation seulement.
int letterCount(String text) => _letter.allMatches(text).length;

/// Réduit un texte à ses lettres de base pour la recherche :
/// les formes de l'alif, du waw et du ya avec hamza ou madda sont
/// rapprochées de la lettre simple, les voyelles et signes sont ignorés,
/// et les mots restent séparés par une espace.
///
/// L'alif est ignoré : l'écriture du mushaf l'omet souvent (alif
/// suscrit), alors qu'on le tape d'habitude.
String searchKey(String text) {
  final out = StringBuffer();
  var pendingSpace = false;
  for (final rune in text.runes) {
    final c = String.fromCharCode(rune);
    if (_space.hasMatch(c)) {
      pendingSpace = out.isNotEmpty;
      continue;
    }
    if (!_letter.hasMatch(c)) continue;
    final simple = _simplify(rune, c);
    if (simple == 'ا') continue;
    if (pendingSpace) {
      out.write(' ');
      pendingSpace = false;
    }
    out.write(simple);
  }
  return out.toString();
}

String _simplify(int rune, String c) {
  // Alif avec hamza, madda ou wasla, et formes d'alif du texte Warsh
  // (U+0870 à U+0882).
  if (c == 'آ' || c == 'أ' || c == 'إ' || c == 'ٱ') return 'ا';
  if (rune >= 0x0870 && rune <= 0x0882) return 'ا';
  if (c == 'ؤ') return 'و';
  if (c == 'ئ' || c == 'ى' || c == 'ۑ' || c == 'ی') return 'ي';
  if (c == 'ے') return 'ي';
  // Ta marbuta et ha se confondent souvent à la saisie.
  if (c == 'ة') return 'ه';
  return c;
}

/// Hasanat d'un verset : 10 par lettre (motivation seulement).
int verseHasanat(String text) => letterCount(text) * 10;

/// Nombre court : 950, 12,3 k, 1,25 M (k pour mille, M pour million).
String compactCount(int n, [String? locale]) {
  String fmt(double x, int decimals) {
    final s = x.toStringAsFixed(decimals);
    final trimmed = s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
    return locale == 'en' ? trimmed : trimmed.replaceAll('.', ',');
  }

  // Les marques LRM gardent « k » et « M » à droite du nombre, même dans
  // une phrase arabe (de droite à gauche). Espace insécable avant le suffixe.
  if (n < 1000) return '$n';
  if (n < 1000000) {
    return '\u200E${fmt(n / 1000, n < 100000 ? 1 : 0)}\u00A0k\u200E';
  }
  return '\u200E${fmt(n / 1000000, n < 100000000 ? 2 : 0)}\u00A0M\u200E';
}
