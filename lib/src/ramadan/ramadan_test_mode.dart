// TEMPORAIRE : test des options de Ramadan hors Ramadan, demandé pour un
// APK de test. À retirer après le test, avec son interrupteur dans les
// réglages (settings_screen.dart) et ses deux réglages (settings.dart).

/// Jours ajoutés à la date réelle pour le calendrier hégirien (0 : rien
/// de simulé).
int hijriTestShiftDays = 0;

/// Jours de Ramadan proposés dans les réglages.
const ramadanTestDays = [1, 15, 21, 27, 29];

/// Jours de Dhul-Hijja proposés dans les réglages (défi des dix premiers
/// jours, Arafa le 9).
const dhulHijjaTestDays = [1, 5, 9];

/// Autres jours proposés pour voir les fenêtres d'annonce : (mois, jour).
const otherTestDays = [
  (month: 10, day: 2, label: 'Shawwal 2'),
  (month: 1, day: 9, label: 'Achoura 9'),
];

/// Nombre de jours à ajouter à [today] pour tomber sur le jour [day] du
/// prochain mois hégirien [month] (Ramadan par défaut), d'après [hijriAt]
/// (calendrier sans simulation).
int? ramadanTestShift(
  int day,
  DateTime today,
  ({int hMonth, int hDay}) Function(DateTime d) hijriAt, {
  int month = 9,
}) {
  for (var i = 0; i < 400; i++) {
    final h = hijriAt(DateTime(today.year, today.month, today.day + i, 12));
    if (h.hMonth == month && h.hDay == day) return i;
  }
  return null;
}
