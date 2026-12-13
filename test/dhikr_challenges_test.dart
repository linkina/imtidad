import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/dhikr_challenges.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/progress/progress.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test(
    'Ayat al-Kursi : 5 prières par jour, gardées après réouverture',
    () async {
      final db = await newDatabaseFactoryMemory().openDatabase('k.db');
      final now = DateTime(2026, 12, 12, 14);
      final store = await DhikrChallengeStore.open(db, clock: () => now);
      final day = store.today;
      await store.setKursi(day, PrayerName.fajr, true);
      await store.setKursi(day, PrayerName.dhuhr, true);
      var p = dhikrChallengeProgress(ChallengeId.kursi, store, now);
      expect((p.read, p.total, p.done), (2, 5, false));
      for (final x in kursiPrayers) {
        await store.setKursi(day, x, true);
      }
      await store.setKursi(day, PrayerName.asr, false);
      await store.setKursi(day, PrayerName.asr, true);
      final again = await DhikrChallengeStore.open(db, clock: () => now);
      p = dhikrChallengeProgress(ChallengeId.kursi, again, now);
      expect(p.done, isTrue);
      expect(again.kursiFullDays, [DateTime(2026, 12, 12)]);
      // Le lendemain repart de zéro.
      final tomorrow = DateTime(2026, 12, 13, 9);
      expect(
        dhikrChallengeProgress(ChallengeId.kursi, again, tomorrow).read,
        0,
      );
    },
  );

  test(
    'salawat : du jeudi 16 h au vendredi, compté pour le vendredi',
    () async {
      final db = await newDatabaseFactoryMemory().openDatabase('s.db');
      final thursdayEvening = DateTime(2026, 12, 10, 20);
      expect(
        challengeDays(ChallengeId.salawat, DateTime(2026, 12, 10, 10)),
        isNull,
      );
      expect(challengeDays(ChallengeId.salawat, thursdayEvening), isNotNull);
      expect(
        challengeDays(ChallengeId.salawat, DateTime(2026, 12, 11, 22)),
        isNotNull,
      );
      expect(
        challengeDays(ChallengeId.salawat, DateTime(2026, 12, 12, 9)),
        isNull,
      );
      final friday = DateTime(2026, 12, 11);
      expect(DhikrChallengeStore.fridayOf(DateTime(2026, 12, 10)), friday);
      expect(DhikrChallengeStore.fridayOf(friday), friday);

      final store = await DhikrChallengeStore.open(
        db,
        clock: () => thursdayEvening,
      );
      await store.setSalawat(friday, 40);
      var p = dhikrChallengeProgress(
        ChallengeId.salawat,
        store,
        thursdayEvening,
      );
      expect((p.read, p.total), (40, salawatGoal));
      await store.setSalawat(friday, 100);
      p = dhikrChallengeProgress(
        ChallengeId.salawat,
        store,
        DateTime(2026, 12, 11, 15),
      );
      expect(p.done, isTrue);
      await store.setSalawat(friday, -3);
      expect(store.salawatOn(friday), 0);
      await store.setSalawat(friday, 120);
      expect(store.salawatFridays, [friday]);
    },
  );

  test('Mon avancement compte les deux défis', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r.db');
    final now = DateTime(2026, 12, 12, 20);
    final dhikr = await DhikrChallengeStore.open(db, clock: () => now);
    for (final x in kursiPrayers) {
      await dhikr.setKursi(DateTime(2026, 12, 12), x, true);
    }
    await dhikr.setKursi(DateTime(2026, 12, 5), PrayerName.fajr, true);
    await dhikr.setSalawat(DateTime(2026, 12, 11), 100);
    await dhikr.setSalawat(DateTime(2026, 11, 27), 100); // hors période
    final r = challengesReport(
      wird: await WirdStore.open(db, clock: () => now),
      hifz: await HifzStore.open(db, clock: () => now),
      siyam: await SiyamStore.open(db, clock: () => now),
      texts: const {},
      hijriAdjust: 0,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 12),
      dhikr: dhikr,
    );
    expect((r.kursiDays, r.salawatFridays, r.total), (1, 1, 2));
  });

  test('Ayat al-Kursi sur l\'Accueil seulement avec les adhkar suivis', () {
    final now = DateTime(2026, 12, 12, 10); // samedi
    expect(currentChallenges(now), isNot(contains(ChallengeId.kursi)));
    expect(
      currentChallenges(now, withAdhkar: true),
      contains(ChallengeId.kursi),
    );
    expect(ChallengeId.kursi.active && ChallengeId.salawat.active, isTrue);
    expect(ChallengeId.dhulHijja.active, isFalse);
  });
}
