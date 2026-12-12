import 'package:timezone/timezone.dart' as tz;

import 'wird_store.dart';

/// Heures des rappels « série en danger » des [days] prochains jours :
/// aujourd'hui seulement si l'objectif n'est pas encore atteint et que
/// l'heure n'est pas passée.
List<tz.TZDateTime> streakReminderTimes(
  WirdStore store,
  tz.Location location,
  DateTime now, {
  int days = 7,
}) {
  if (!store.remindStreak) return const [];
  final n = tz.TZDateTime.from(now, location);
  final m = store.streakMinutes;
  return [
    for (var d = 0; d < days; d++)
      tz.TZDateTime(location, n.year, n.month, n.day + d, m ~/ 60, m % 60),
  ].where((t) {
    if (!t.isAfter(n)) return false;
    // Jour en pause : pas de rappel.
    if (store.isPaused(DateTime(t.year, t.month, t.day))) return false;
    final today = t.day == n.day && t.month == n.month && t.year == n.year;
    return !(today && store.reachedOn(DateTime(n.year, n.month, n.day)));
  }).toList();
}
