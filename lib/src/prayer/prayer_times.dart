import 'package:adhan_dart/adhan_dart.dart';
import 'package:timezone/timezone.dart' as tz;

import 'city.dart';
import 'prayer_settings.dart';

/// Heures d'une journée, dans le fuseau de la ville.
class DayPrayers {
  DayPrayers(this.date, this.times);

  /// Jour civil (année, mois, jour) dans le fuseau de la ville.
  final DateTime date;
  final Map<PrayerName, tz.TZDateTime> times;

  tz.TZDateTime operator [](PrayerName p) => times[p]!;
}

/// Calcule les heures du jour [day] (année, mois, jour) pour [city].
DayPrayers computeDay(
  City city,
  DateTime day, {
  required CalculationMethod method,
  Madhab madhab = Madhab.shafi,
  Map<PrayerName, int> adjustments = const {},
}) {
  final location = tz.getLocation(city.timezone);
  final params = parametersFor(method)..madhab = madhab;
  params.adjustments = {
    Prayer.fajr: adjustments[PrayerName.fajr] ?? 0,
    Prayer.sunrise: adjustments[PrayerName.sunrise] ?? 0,
    Prayer.dhuhr: adjustments[PrayerName.dhuhr] ?? 0,
    Prayer.asr: adjustments[PrayerName.asr] ?? 0,
    Prayer.maghrib: adjustments[PrayerName.maghrib] ?? 0,
    Prayer.isha: adjustments[PrayerName.isha] ?? 0,
  };
  final pt = PrayerTimes(
    // Midi local de la ville : la bibliothèque n'utilise que la date.
    date: tz.TZDateTime(location, day.year, day.month, day.day, 12),
    coordinates: Coordinates(city.latitude, city.longitude),
    calculationParameters: params,
  );
  tz.TZDateTime local(DateTime utc) => tz.TZDateTime.from(utc, location);
  return DayPrayers(DateTime(day.year, day.month, day.day), {
    PrayerName.fajr: local(pt.fajr),
    PrayerName.sunrise: local(pt.sunrise),
    PrayerName.dhuhr: local(pt.dhuhr),
    PrayerName.asr: local(pt.asr),
    PrayerName.maghrib: local(pt.maghrib),
    PrayerName.isha: local(pt.isha),
  });
}

/// Heures du jour avec les réglages de l'utilisateur.
DayPrayers computeWithSettings(City city, DateTime day, PrayerSettings s) =>
    computeDay(
      city,
      day,
      method: s.method,
      madhab: s.madhab,
      adjustments: {for (final p in PrayerName.values) p: s.adjustment(p)},
    );

/// Jour civil actuel dans le fuseau de la ville.
DateTime todayIn(City city, DateTime now) {
  final t = tz.TZDateTime.from(now, tz.getLocation(city.timezone));
  return DateTime(t.year, t.month, t.day);
}

/// Prochaine prière (hors lever du soleil) après [now], quitte à passer
/// au Fajr du lendemain.
(PrayerName, tz.TZDateTime) nextPrayer(
  City city,
  DateTime now,
  DayPrayers Function(DateTime day) compute,
) {
  final today = todayIn(city, now);
  for (final day in [today, today.add(const Duration(days: 1))]) {
    final d = compute(day);
    for (final p in PrayerName.values) {
      if (p == PrayerName.sunrise) continue;
      if (d[p].isAfter(now)) return (p, d[p]);
    }
  }
  final d = compute(today.add(const Duration(days: 2)));
  return (PrayerName.fajr, d[PrayerName.fajr]);
}
