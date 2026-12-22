import '../adhkar/adhkar_store.dart' show adhkarDay;
import '../challenges/challenges.dart';
import '../siyam/siyam_store.dart' show hijriOf;

/// Grands événements annoncés par une fenêtre à l'ouverture de l'app, une
/// fois par année hégirienne. Chacun ouvre son défi.
enum AppEvent {
  // Du plus précis au plus large : quand deux sont en cours (dix dernières
  // nuits pendant Ramadan, Arafa pendant les dix jours), le premier passe.
  lastTen(ChallengeId.laylatQadr, covers: ramadan),
  arafa(ChallengeId.arafa, covers: dhulHijja),
  ramadan(ChallengeId.ramadanKhatma),
  dhulHijja(ChallengeId.dhulHijja),
  shawwal(ChallengeId.shawwal),
  ashura(ChallengeId.ashura),
  sacredMonths(ChallengeId.sacredTasbih);

  const AppEvent(this.challenge, {this.covers});

  final ChallengeId challenge;

  /// Événement plus large déjà en cours, qu'on n'annonce plus après
  /// celui-ci (même année).
  final AppEvent? covers;
}

/// Clé « déjà vu » d'un événement pour l'année hégirienne en cours (pour
/// les mois sacrés : pour la période en cours, Rajab ou Dhul-Qa'da à
/// Muharram).
String eventSeenKey(AppEvent e, DateTime now, int hijriAdjust) =>
    e == AppEvent.sacredMonths
    ? '${e.name}-${monthTasbihPeriod(adhkarDay(now), hijriAdjust)}'
    : '${e.name}-${hijriOf(adhkarDay(now), hijriAdjust).hYear}';

/// Événement à annoncer à [now], ou null s'il n'y en a pas ou s'il a déjà
/// été montré cette année ([seen]).
AppEvent? eventToAnnounce(DateTime now, int hijriAdjust, Set<String> seen) {
  for (final e in AppEvent.values) {
    if (!challengeOpen(e.challenge, now, hijriAdjust)) continue;
    if (seen.contains(eventSeenKey(e, now, hijriAdjust))) continue;
    return e;
  }
  return null;
}

/// Clés à noter comme vues quand [e] est montré : lui, et l'événement plus
/// large qu'il couvre.
List<String> seenKeysFor(AppEvent e, DateTime now, int hijriAdjust) => [
  eventSeenKey(e, now, hijriAdjust),
  if (e.covers != null) eventSeenKey(e.covers!, now, hijriAdjust),
];
