import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/prayer/prayer_times.dart';
import 'package:imtidad/src/tabs/home_tab.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

DayPrayers _day(DateTime d) {
  tz.TZDateTime at(int h, [int m = 0]) =>
      tz.TZDateTime.utc(d.year, d.month, d.day, h, m);
  return DayPrayers(d, {
    PrayerName.fajr: at(5),
    PrayerName.sunrise: at(7),
    PrayerName.dhuhr: at(12),
    PrayerName.asr: at(15),
    PrayerName.maghrib: at(17),
    PrayerName.isha: at(19),
  });
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  final today = _day(DateTime(2026, 12, 13));

  test('à mi-chemin entre le Fajr et le Dhuhr (le lever ne compte pas)', () {
    final now = DateTime.utc(2026, 12, 13, 8, 30);
    final p = prayerProgress(_day, today, today[PrayerName.dhuhr], now);
    expect(p, closeTo(0.5, 0.001));
  });

  test("avant le Fajr, on part de l'Isha de la veille", () {
    final now = DateTime.utc(2026, 12, 13, 0);
    final p = prayerProgress(_day, today, today[PrayerName.fajr], now);
    // 19 h la veille -> 5 h : 5 h sur 10 h.
    expect(p, closeTo(0.5, 0.001));
  });
}
