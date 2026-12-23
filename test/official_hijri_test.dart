import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:imtidad/src/app/official_hijri.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Dates fictives, seulement pour tester le mécanisme.
Map<String, Object?> sample() => {
  'format': 1,
  'countries': {
    'MA': {'1400-09': '2000-01-10', '1400-10': '2000-02-08'},
    'xx': {'1400-09': '2000-01-01'},
    'SA': {'1400-09': 'pas une date', '1400-13': '2000-01-01'},
  },
};

void main() {
  tearDown(() {
    officialHijri
      ..apply({'format': 1, 'countries': <String, Object?>{}})
      ..countryOf = () => null;
  });

  test('lecture stricte du document', () {
    expect(OfficialHijri.parse({'format': 2}), isNull);
    expect(OfficialHijri.parse({}), isNull);
    final p = OfficialHijri.parse(sample())!;
    expect(p.keys, ['MA']);
    expect(p['MA']!.map((m) => m.key), ['1400-09', '1400-10']);
  });

  test('jour couvert par une date officielle', () {
    final o = OfficialHijri()..apply(sample());
    final h = o.lookupIn('MA', DateTime(2000, 1, 10))!;
    expect([h.hYear, h.hMonth, h.hDay], [1400, 9, 1]);
    final h2 = o.lookupIn('MA', DateTime(2000, 2, 7))!;
    expect([h2.hMonth, h2.hDay], [9, 29]);
    // Le mois suivant annoncé l'emporte (Ramadan de 29 jours ici).
    final h3 = o.lookupIn('MA', DateTime(2000, 2, 8))!;
    expect([h3.hMonth, h3.hDay], [10, 1]);
    // Avant la première date, après 30 jours, ou autre pays : rien.
    expect(o.lookupIn('MA', DateTime(2000, 1, 9)), isNull);
    expect(o.lookupIn('MA', DateTime(2000, 3, 9)), isNull);
    expect(o.lookupIn('SA', DateTime(2000, 1, 10)), isNull);
  });

  // 1er Rajab 1448 au Maroc : 11 décembre 2026 (annonce du Ministère des
  // Habous), un jour après le calendrier calculé.
  const rajab = {
    'format': 1,
    'countries': {
      'MA': {'1448-07': '2026-12-11'},
    },
  };
  List<int> ymd(HijriCalendar h) => [h.hYear, h.hMonth, h.hDay];

  test('mois suivant pas encore annoncé : la suite sans saut', () {
    final o = OfficialHijri()..apply(rajab);
    expect(ymd(o.lookupIn('MA', DateTime(2026, 12, 23))!), [1448, 7, 13]);
    var before = o.lookupIn('MA', DateTime(2026, 12, 11))!;
    for (var i = 1; i < 200; i++) {
      final h = o.lookupIn('MA', DateTime(2026, 12, 11 + i))!;
      if (h.hDay == 1) {
        expect(before.hDay, anyOf(29, 30));
        expect(h.hMonth, before.hMonth % 12 + 1);
      } else {
        expect([h.hMonth, h.hDay], [before.hMonth, before.hDay + 1]);
      }
      before = h;
    }
    expect(ymd(o.lookupIn('MA', DateTime(2027, 1, 9))!), [1448, 7, 30]);
    expect(ymd(o.lookupIn('MA', DateTime(2027, 1, 10))!), [1448, 8, 1]);
  });

  test('le décalage s\'ajoute à la date officielle et part de 0', () async {
    SharedPreferences.setMockInitialValues({'settings.hijriAdjust': -1});
    final s = await AppSettings.open();
    expect(s.hijriAdjust, -1);
    final now = DateTime.now();
    final month = HijriCalendar.fromDate(now);
    String two(int n) => n.toString().padLeft(2, '0');
    officialHijri
      ..countryOf = (() => 'MA')
      ..apply({
        'format': 1,
        'countries': {
          'MA': {
            '${month.hYear}-${two(month.hMonth)}':
                '${now.year}-${two(now.month)}-${two(now.day)}',
          },
        },
      });
    expect(s.hijriAdjust, 0);
    expect(hijriOf(now, s.hijriAdjust).hDay, 1);
    await s.setHijriAdjust(1);
    expect(hijriOf(now, s.hijriAdjust).hDay, 2);
    // Sans date officielle, l'ancien réglage revient.
    officialHijri.countryOf = () => 'FR';
    expect(s.hijriAdjust, -1);
  });

  test('hijriOf : date officielle, sinon calcul avec décalage', () {
    final day = DateTime(2000, 1, 12);
    final calc = HijriCalendar.fromDate(DateTime(2000, 1, 13, 12));
    officialHijri.countryOf = () => 'MA';
    expect(hijriOf(day, 1).hDay, calc.hDay); // pas encore de données
    officialHijri.apply(sample());
    final h = hijriOf(day, 1);
    expect([h.hYear, h.hMonth, h.hDay], [1400, 9, 4]);
    officialHijri.countryOf = () => 'FR';
    expect(hijriOf(day, 1).hDay, calc.hDay);
  });

  test('cache sur le téléphone et mise à jour', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final o = OfficialHijri();
    var notified = 0;
    o.addListener(() => notified++);
    expect(await o.refresh(prefs, () async => null), isFalse);
    expect(await o.refresh(prefs, () async => {'format': 9}), isFalse);
    expect(await o.refresh(prefs, () async => sample()), isTrue);
    expect(await o.refresh(prefs, () async => sample()), isFalse);
    expect(notified, 1);
    final again = OfficialHijri()..loadCache(prefs);
    expect(again.lookupIn('MA', DateTime(2000, 1, 10))!.hMonth, 9);
  });
}
