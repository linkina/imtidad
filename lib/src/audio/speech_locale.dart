/// Langue demandée à la reconnaissance vocale du téléphone pour le tasmi3.
///
/// Sur Android 13 et plus, la liste des langues renvoyée par le téléphone
/// ne contient souvent que les langues téléchargées pour la reconnaissance
/// hors ligne : l'arabe peut manquer alors que la reconnaissance en ligne
/// le comprend très bien. On ne bloque donc jamais sur cette liste : on
/// demande l'arabe quand même, et on ne prévient que si la reconnaissance
/// répond elle-même que la langue n'est pas prise en charge.
const defaultArabicLocale = 'ar-SA';

/// Choisit l'arabe dans [available] (ar-SA de préférence), sinon
/// [defaultArabicLocale].
String pickArabicLocale(Iterable<String> available) {
  final ar = [
    for (final id in available)
      if (id.toLowerCase().startsWith('ar')) id,
  ];
  for (final id in ar) {
    if (id == 'ar-SA' || id == 'ar_SA') return id;
  }
  return ar.isEmpty ? defaultArabicLocale : ar.first;
}

/// Erreurs de la reconnaissance qui veulent dire « langue non prise en
/// charge » (codes Android 13 et plus).
bool isLanguageError(String errorMsg) =>
    errorMsg == 'error_language_not_supported' ||
    errorMsg == 'error_language_unavailable';
