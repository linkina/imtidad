import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/prayer/city.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/siyam/siyam_notifications.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const casablanca = City(
  name: 'Casablanca',
  country: 'MA',
  latitude: 33.5883,
  longitude: -7.6114,
  timezone: 'Africa/Casablanca',
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  Future<(SiyamStore, void Function(DateTime))> open(DateTime start) async {
    final db = await newDatabaseFactoryMemory().openDatabase('s.db');
    var now = start;
    final store = await SiyamStore.open(db, clock: () => now);
    return (store, (DateTime d) => now = d);
  }

  test('type de jeûne proposé selon le calendrier', () {
    // 11/12/2026 = 2 Rajab 1448 (Umm al-Qura), un vendredi.
    final h = hijriOf(DateTime(2026, 12, 11), 0);
    expect((h.hMonth, h.hDay), (7, 2));
    // 13 Rajab = 22/12/2026 (mardi) : ayyam al-bid.
    expect(suggestedKind(DateTime(2026, 12, 22), 0), FastKind.bid);
    expect(suggestedKind(DateTime(2026, 12, 14), 0), FastKind.mondayThursday);
    expect(suggestedKind(DateTime(2026, 12, 11), 0), FastKind.voluntary);
    // Le réglage ±2 jours décale le calendrier hégirien.
    expect(suggestedKind(DateTime(2026, 12, 21), 1), FastKind.bid);
  });

  test('qada : le compteur baisse et remonte', () async {
    final (store, _) = await open(DateTime(2026, 12, 11, 10));
    await store.setQada(3);
    await store.markFast(DateTime(2026, 12, 10), FastKind.qada);
    expect(store.qadaRemaining, 2);
    expect(store.qadaDone, 1);
    await store.markFast(DateTime(2026, 12, 10), FastKind.mondayThursday);
    expect(store.qadaRemaining, 3, reason: 'le jour n\'est plus un qada');
    await store.markFast(DateTime(2026, 12, 10), FastKind.qada);
    await store.unmarkFast(DateTime(2026, 12, 10));
    expect(store.qadaRemaining, 3);
    expect(store.totalFasts, 0);
  });

  test('statistiques et série des lundis et jeudis', () async {
    final (store, setNow) = await open(DateTime(2026, 12, 11, 10));
    // Lundi 7, jeudi 10 décembre ; le jeudi 3 est manqué.
    await store.markFast(DateTime(2026, 12, 7), FastKind.mondayThursday);
    await store.markFast(DateTime(2026, 12, 10), FastKind.mondayThursday);
    await store.markFast(DateTime(2026, 11, 30), FastKind.mondayThursday);
    expect(store.mondayThursdayStreak, 2);
    expect(store.fastsInMonth(2026, 12), 2);
    expect(store.totalFasts, 3);
    // Le lundi 14 en cours ne casse pas la série.
    setNow(DateTime(2026, 12, 14, 9));
    expect(store.mondayThursdayStreak, 2);
    setNow(DateTime(2026, 12, 15, 9));
    expect(store.mondayThursdayStreak, 0, reason: 'lundi 14 manqué');
  });

  test('Ramadan et défis du jeûne', () async {
    // Ramadan 1448 commence vers le 8 février 2027.
    final ramadanStart = DateTime(2027, 2, 8);
    expect(hijriOf(ramadanStart, 0).hMonth, 9);
    final (store, setNow) = await open(DateTime(2027, 2, 12, 10));
    for (var d = 0; d < 5; d++) {
      final day = DateTime(2027, 2, 8 + d);
      await store.markFast(day, suggestedKind(day, 0));
    }
    expect(store.ramadanFasts(0), 5);

    // Shawwal 1448 : l'Aïd ne compte pas, 6 jours au plus.
    final shawwal1 = DateTime(2027, 3, 10);
    expect(hijriOf(shawwal1, 0).hMonth, 10);
    final now = DateTime(2027, 3, 20, 10);
    setNow(now);
    expect(fastingChallengeOpen(ChallengeId.shawwal, now, 0), isTrue);
    expect(currentChallenges(now), contains(ChallengeId.shawwal));
    for (var d = 0; d < 8; d++) {
      await store.markFast(DateTime(2027, 3, 10 + d), FastKind.voluntary);
    }
    final p = fastingChallengeProgress(ChallengeId.shawwal, store, now, 0);
    expect((p.read, p.total, p.done), (6, 6, true));
  });

  test('rappels : la veille à 21 h et avant le Fajr', () async {
    SharedPreferences.setMockInitialValues({});
    final prayers = await PrayerSettings.open();
    await prayers.setCity(casablanca);
    final (store, _) = await open(DateTime(2026, 12, 11, 10));
    expect(
      planFastReminders(store, prayers, 0, DateTime(2026, 12, 11, 10)),
      isEmpty,
    );
    await store.setReminders(mondayThursday: true, time: ReminderTime.both);
    final plan = planFastReminders(
      store,
      prayers,
      0,
      DateTime(2026, 12, 11, 10),
      days: 4,
    );
    // Lundi 14 : rappel dimanche 13 à 21 h, puis avant le Fajr du 14.
    expect(plan, hasLength(2));
    expect(plan[0].eve, isTrue);
    expect((plan[0].time.day, plan[0].time.hour), (13, eveHour));
    expect(plan[1].eve, isFalse);
    expect(plan[1].time.day, 14);
    expect(plan[1].time.hour, lessThan(6));
  });
}
