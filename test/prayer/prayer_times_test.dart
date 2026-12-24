import 'dart:convert';
import 'dart:io';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtidad/src/prayer/city.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/prayer/prayer_times.dart';
import 'package:imtidad/src/prayer/qibla_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const casablanca = City(
  name: 'Casablanca',
  country: 'MA',
  latitude: 33.5883,
  longitude: -7.6114,
  timezone: 'Africa/Casablanca',
);
const paris = City(
  name: 'Paris',
  country: 'FR',
  latitude: 48.8534,
  longitude: 2.3488,
  timezone: 'Europe/Paris',
);
const makkah = City(
  name: 'Mecca',
  country: 'SA',
  latitude: 21.4266,
  longitude: 39.8256,
  timezone: 'Asia/Riyadh',
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('méthode officielle selon le pays', () {
    expect(methodForCountry('MA'), CalculationMethod.morocco);
    expect(methodForCountry('SA'), CalculationMethod.ummAlQura);
    expect(methodForCountry('TR'), CalculationMethod.turkiye);
    expect(methodForCountry('US'), CalculationMethod.northAmerica);
    expect(methodForCountry('BE'), CalculationMethod.muslimWorldLeague);
  });

  test('les heures sont dans l\'ordre, toute l\'année', () {
    for (final city in [casablanca, paris, makkah]) {
      for (var m = 1; m <= 12; m++) {
        final d = computeDay(
          city,
          DateTime(2026, m, 15),
          method: methodForCountry(city.country),
        );
        final times = [for (final p in PrayerName.values) d[p]];
        for (var i = 1; i < times.length; i++) {
          expect(times[i].isAfter(times[i - 1]), isTrue, reason: '$city $m');
        }
        expect(d[PrayerName.fajr].day, 15);
        expect(d[PrayerName.isha].day, 15);
      }
    }
  });

  test('ajustements manuels et madhab hanafi', () {
    final day = DateTime(2026, 12, 11);
    final base = computeDay(casablanca, day, method: CalculationMethod.morocco);
    final moved = computeDay(
      casablanca,
      day,
      method: CalculationMethod.morocco,
      adjustments: {PrayerName.isha: 3},
    );
    expect(
      moved[PrayerName.isha].difference(base[PrayerName.isha]).inMinutes,
      3,
    );
    final hanafi = computeDay(
      casablanca,
      day,
      method: CalculationMethod.morocco,
      madhab: Madhab.hanafi,
    );
    expect(hanafi[PrayerName.asr].isAfter(base[PrayerName.asr]), isTrue);
  });

  test('prochaine prière : après le Isha, le Fajr du lendemain', () {
    DayPrayers compute(DateTime d) =>
        computeDay(casablanca, d, method: CalculationMethod.morocco);
    final today = compute(DateTime(2026, 12, 11));
    final late = today[PrayerName.isha].add(const Duration(minutes: 5));
    final (p, at) = nextPrayer(casablanca, late, compute);
    expect(p, PrayerName.fajr);
    expect(at.day, 12);
    final noon = today[PrayerName.dhuhr].subtract(const Duration(minutes: 1));
    expect(nextPrayer(casablanca, noon, compute).$1, PrayerName.dhuhr);
  });

  test('qibla : direction depuis Casablanca et Paris', () {
    expect(
      qiblaBearing(casablanca.latitude, casablanca.longitude),
      closeTo(94, 2),
    );
    expect(qiblaBearing(paris.latitude, paris.longitude), closeTo(119, 2));
  });

  test('cap du téléphone à partir des capteurs', () {
    // Téléphone à plat, haut du téléphone vers le nord magnétique.
    expect(headingFrom([0, 0, 9.8], [0, 20, -40]), closeTo(0, 0.5));
    // Côté droit vers le nord : le haut pointe vers l'ouest.
    expect(headingFrom([0, 0, 9.8], [20, 0, -40]), closeTo(270, 0.5));
    // Côté gauche vers le nord : le haut pointe vers l'est.
    expect(headingFrom([0, 0, 9.8], [-20, 0, -40]), closeTo(90, 0.5));
  });

  test('liste des villes intégrée', () {
    final db = CityDatabase.parse(File(CityDatabase.asset).readAsStringSync());
    expect(db.cities.length, greaterThan(1000));
    final casa = db.search('casa').first;
    expect(casa.country, 'MA');
    expect(db.search('fès').first.name, 'Fes');
    expect(db.search('الرباط').first.name, 'Rabat');
    final near = db.nearest(33.59, -7.61)!;
    expect(near.timezone, 'Africa/Casablanca');
    for (final c in db.cities.where((c) => c.country == 'MA')) {
      expect(c.timezone, 'Africa/Casablanca');
    }
  });

  test('noms arabes : tout le Maroc, et la ville déjà enregistrée', () async {
    final db = CityDatabase.parse(File(CityDatabase.asset).readAsStringSync());
    for (final c in db.cities.where((c) => c.country == 'MA')) {
      expect(
        c.label('ar'),
        matches(RegExp(r'^[\u0621-\u064a ]+$')),
        reason: c.name,
      );
    }
    // Position GPS enregistrée quand la liste n'avait pas le nom arabe.
    SharedPreferences.setMockInitialValues({});
    final settings = await PrayerSettings.open();
    await settings.setCity(
      const City(
        name: 'Gueznaia',
        country: 'MA',
        latitude: 35.71,
        longitude: -5.9,
        timezone: 'Africa/Casablanca',
      ),
    );
    await settings.fillArabicCityName(db);
    expect(settings.city!.label('ar'), 'اكزناية');
    expect(settings.city!.label('fr'), 'Gueznaia');
    expect(settings.city!.latitude, 35.71);
  });

  test(
    'Maroc : heures vérifiées avec le calendrier des Habous (12/12/2026)',
    () {
      final ref = jsonDecode(
        File('test/fixtures/habous_2026-12-12.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final db = CityDatabase.parse(
        File(CityDatabase.asset).readAsStringSync(),
      );
      final tolerance = ref['tolerance_minutes'] as int;
      (ref['cities'] as Map<String, dynamic>).forEach((name, times) {
        final city = db.cities.firstWhere(
          (c) => c.name == name && c.country == 'MA',
        );
        final d = computeDay(
          city,
          DateTime(2026, 12, 12),
          method: methodForCountry('MA'),
        );
        for (final (i, p) in PrayerName.values.indexed) {
          final hm = (times as List)[i] as String;
          final expected =
              int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));
          final got = d[p].hour * 60 + d[p].minute;
          expect(
            (got - expected).abs(),
            lessThanOrEqualTo(tolerance),
            reason: '$name ${p.name}',
          );
        }
      });
    },
  );
}
