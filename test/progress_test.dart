import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/progress/progress.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_notifications.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'hifz_store_test.dart' show fakeText;

void main() {
  setUpAll(tzdata.initializeTimeZones);
  final text = fakeText();

  test('période et ancienneté', () {
    final start = DateTime(2025, 3, 15);
    final today = DateTime(2026, 12, 11);
    expect(periodStart(ProgressPeriod.all, today, start), start);
    expect(
      periodStart(ProgressPeriod.months3, today, start),
      DateTime(2026, 9, 11),
    );
    // Jamais avant le début d'utilisation.
    expect(periodStart(ProgressPeriod.years3, today, start), start);
    expect(seniority(start, today), (1, 8));
    expect(seniority(DateTime(2026, 12, 1), today), (0, 0));
  });

  test('wird, siyam, défis et graphiques sur une période', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('p.db');
    var now = DateTime(2026, 12, 10, 20); // jeudi soir
    final wird = await WirdStore.open(db, clock: () => now);
    final hifz = await HifzStore.open(db, clock: () => now);
    final siyam = await SiyamStore.open(db, clock: () => now);
    await wird.setGoal(WirdUnit.verses, 3);
    // Sourate 18 lue jeudi (versets 1 à 3) et vendredi (4 à 6).
    final k = text.indexOf(18, 1);
    await wird.recordRead(Riwaya.hafs, text, [k, k + 1, k + 2], advance: false);
    now = DateTime(2026, 12, 11, 10);
    await wird.recordRead(Riwaya.hafs, text, [
      k + 3,
      k + 4,
      k + 5,
    ], advance: false);
    await siyam.markFast(DateTime(2026, 12, 10), FastKind.mondayThursday);

    final from = DateTime(2026, 12, 1), to = DateTime(2026, 12, 11);
    final w = wirdReport(wird, from, to);
    expect(w.verses, 6);
    expect(w.readingDays, 2);
    expect(w.longestStreak, 2);
    final s = siyamReport(siyam, from, to);
    expect((s.fasts, s.mondayThursday), (1, 1));
    final c = challengesReport(
      wird: wird,
      hifz: hifz,
      siyam: siyam,
      texts: {Riwaya.hafs: text},
      hijriAdjust: 0,
      from: from,
      to: to,
    );
    expect(c.kahfFridays, 1);
    expect(lastDays(wird, hifz, to).last.$2, 3);
    expect(monthlyVerses(wird, from, to), [(DateTime(2026, 12), 6)]);
  });

  test(
    '« série en danger » : pas ce soir si l\'objectif est atteint',
    () async {
      final db = await newDatabaseFactoryMemory().openDatabase('s.db');
      var now = DateTime(2026, 12, 11, 10);
      final wird = await WirdStore.open(db, clock: () => now);
      await wird.setGoal(WirdUnit.verses, 2);
      await wird.setReminders(remindStreak: true, streakMinutes: 21 * 60);
      final loc = tz.getLocation('Africa/Casablanca');
      final before = streakReminderTimes(wird, loc, now);
      expect(before.first.day, 11);
      expect(before, hasLength(7));
      await wird.recordRead(Riwaya.hafs, text, [0, 1], advance: false);
      final after = streakReminderTimes(wird, loc, now);
      expect(after.first.day, 12);
      expect(after, hasLength(6));
    },
  );

  test('taux d\'erreurs en tasmi3', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('t.db');
    final now = DateTime(2026, 12, 11, 10);
    final hifz = await HifzStore.open(db, clock: () => now);
    await hifz.recordTasmi3(words: 40, errors: 2);
    await hifz.recordTasmi3(words: 60, errors: 8);
    await hifz.recordTasmi3();
    final r = hifzReport(
      hifz,
      Riwaya.hafs,
      text.allVerses.length,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
    );
    expect(r.tasmi3, 3);
    expect(r.tasmi3ErrorRate, closeTo(10, 1e-9));
  });
}
