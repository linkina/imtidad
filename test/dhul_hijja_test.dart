import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/dhul_hijja.dart';
import 'package:imtidad/src/ramadan/ramadan_test_mode.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:sembast/sembast_memory.dart';

/// Premier jour de Dhul-Hijja après [from], d'après le calendrier calculé.
DateTime firstOfDhulHijja(DateTime from) {
  for (var i = 0; i < 400; i++) {
    final d = DateTime(from.year, from.month, from.day + i);
    final h = hijriOf(d, 0);
    if (h.hMonth == 12 && h.hDay == 1) return d;
  }
  throw StateError('introuvable');
}

void main() {
  tearDown(() => hijriTestShiftDays = 0);

  test('ouvert du 1 au 10 Dhul-Hijja seulement', () {
    final day1 = firstOfDhulHijja(DateTime(2027, 1, 1));
    final dates = dhulHijjaDates(day1, 0)!;
    expect(dates, hasLength(10));
    expect(dates.first, day1);
    final day10 = dates.last;
    expect(hijriOf(day10, 0).hDay, 10);
    expect(dhulHijjaDates(day10, 0)!.first, day1);
    expect(dhulHijjaDates(day10.add(const Duration(days: 1)), 0), isNull);
    expect(dhulHijjaDates(day1.subtract(const Duration(days: 1)), 0), isNull);

    final noon = DateTime(day1.year, day1.month, day1.day + 4, 12);
    expect(ChallengeId.dhulHijja.active, isTrue);
    expect(challengeOpen(ChallengeId.dhulHijja, noon, 0), isTrue);
    expect(currentChallenges(noon), contains(ChallengeId.dhulHijja));
    expect(
      currentChallenges(day10.add(const Duration(days: 2))),
      isNot(contains(ChallengeId.dhulHijja)),
    );
  });

  test('un jour compte avec le matin, le soir et du dhikr en plus', () async {
    final day1 = firstOfDhulHijja(DateTime(2027, 1, 1));
    var now = DateTime(day1.year, day1.month, day1.day, 9);
    final db = await newDatabaseFactoryMemory().openDatabase('dh1.db');
    final store = await AdhkarStore.open(db, clock: () => now);
    final dates = dhulHijjaDates(store.today, 0)!;

    // Séances finies avec un dhikr saisi par l'utilisateur (aucun vrai
    // texte ici).
    final item = await store.addTasbihItem(label: 'x', goal: 1);
    Future<void> session(AdhkarMoment m) async {
      final d = item.asDhikr(m);
      await store.increment(m, d, [d]);
    }

    await session(AdhkarMoment.morning);
    await session(AdhkarMoment.evening);
    var day = dhulHijjaDay(store, dates.first);
    expect(day.morning && day.evening, isTrue);
    expect(day.more, isFalse);
    expect(dhulHijjaProgress(store, dates).read, 0);

    await store.tasbihTap();
    expect(dhulHijjaDay(store, dates.first).done, isTrue);
    expect(dhulHijjaProgress(store, dates).read, 1);

    // Jour 2 : un de « Mes adkar » sans moment compte comme dhikr en plus.
    now = DateTime(day1.year, day1.month, day1.day + 1, 9);
    final free = await store.addTasbihItem(
      label: 'libre',
      goal: 3,
      select: false,
    );
    await session(AdhkarMoment.morning);
    await session(AdhkarMoment.evening);
    expect(dhulHijjaDay(store, dates[1]).more, isFalse);
    await store.myIncrement(free);
    expect(dhulHijjaDay(store, dates[1]).done, isTrue);

    final again = await AdhkarStore.open(db, clock: () => now);
    expect(again.myFreeOn(dates[1]), isTrue);
    expect(dhulHijjaProgress(again, dates).read, 2);
    expect(dhulHijjaProgress(again, dates).total, 10);
  });

  test('le mode test peut simuler un jour de Dhul-Hijja', () {
    final today = DateTime(2026, 12, 13);
    for (final day in dhulHijjaTestDays) {
      final shift = ramadanTestShift(day, today, (d) {
        final h = realHijriOf(d, 0);
        return (hMonth: h.hMonth, hDay: h.hDay);
      }, month: 12);
      expect(shift, isNotNull);
      hijriTestShiftDays = shift!;
      final h = hijriOf(today, 0);
      expect((h.hMonth, h.hDay), (12, day));
      expect(dhulHijjaDates(today, 0), isNotNull);
    }
  });
}
