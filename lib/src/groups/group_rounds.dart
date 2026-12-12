import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import 'group_backend.dart';
import 'group_models.dart';

/// Premier Fajr après [after], selon la ville et les réglages de prière.
/// Sans ville : 5 h (heure du téléphone).
DateTime nextFajrAfter(DateTime after) {
  try {
    final city = prayerSettings.city;
    if (city != null) {
      final today = todayIn(city, after);
      for (var i = 0; i < 3; i++) {
        final fajr = computeWithSettings(
          city,
          today.add(Duration(days: i)),
          prayerSettings,
        )[PrayerName.fajr];
        if (fajr.isAfter(after)) return fajr;
      }
    }
  } catch (_) {
    // Réglages pas encore chargés ou fuseau inconnu : valeur par défaut.
  }
  final d = after.toLocal();
  final five = DateTime(d.year, d.month, d.day, 5);
  return five.isAfter(after) ? five : DateTime(d.year, d.month, d.day + 1, 5);
}

final _starting = <String>{};

/// Lance la khatma suivante quand c'est le moment (nombre de personnes
/// atteint, ou khatma précédente lue et échéance passée). Une seule
/// tentative par khatma ; la transaction ignore un doublon.
/// L'entrée libre démarre seulement par le bouton de la créatrice.
Future<void> maybeStartRound(
  GroupBackend backend,
  Group g,
  Iterable<Part> parts,
  DateTime now, {
  DateTime Function(DateTime after) nextFajr = nextFajrAfter,
}) async {
  if (!g.kind.assigned) return;
  if (g.kind == GroupKind.open && g.round == 0) return;
  if (!canStartNext(g, parts, now)) return;
  final key = '${g.id}/${g.round}';
  if (!_starting.add(key)) return;
  final (start, deadline) = nextRoundTimes(g, now, nextFajr);
  try {
    await backend.startRound(g, start, deadline);
  } catch (_) {
    _starting.remove(key);
  }
}

/// Lancement manuel par la créatrice (avant d'avoir le nombre prévu, ou
/// pour l'entrée libre).
Future<void> startRoundNow(GroupBackend backend, Group g, DateTime now) {
  final (start, deadline) = nextRoundTimes(g, now, nextFajrAfter);
  return backend.startRound(g, start, deadline);
}
