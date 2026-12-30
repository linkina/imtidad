import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/laylat_qadr.dart';
import 'package:sembast/sembast_memory.dart';

import 'ramadan_khatma_test.dart' show firstDayOf;

void main() {
  final ramadan1 = firstDayOf(9, 1);
  DateTime day(int n, int hour) =>
      DateTime(ramadan1.year, ramadan1.month, ramadan1.day + n - 1, hour);

  test('la nuit N commence le soir du jour N-1', () {
    // Dans la journée du 20, la nuit qui vient est la nuit 21.
    expect(qadrNight(day(19, 15), 0), isNull);
    expect(qadrNight(day(20, 10), 0)?.night, 21);
    expect(qadrNight(day(20, 21), 0)?.night, 21);
    // Après minuit, c'est encore la nuit commencée la veille.
    expect(qadrNight(day(21, 2), 0)?.night, 21);
    expect(qadrNight(day(21, 10), 0)?.night, 22);
    expect(qadrNight(day(27, 1), 0)?.night, 27);
    final n = qadrNight(day(25, 22), 0)!;
    expect(n.last, anyOf(29, 30));
    expect(n.total, n.last - 20);
  });

  test("le défi n'est ouvert que pendant les dix dernières nuits", () {
    expect(challengeOpen(ChallengeId.laylatQadr, day(10, 12), 0), isFalse);
    expect(challengeOpen(ChallengeId.laylatQadr, day(23, 12), 0), isTrue);
    expect(currentChallenges(day(23, 12)), contains(ChallengeId.laylatQadr));
    expect(
      currentChallenges(day(10, 12)),
      isNot(contains(ChallengeId.laylatQadr)),
    );
  });

  test('nuits impaires', () {
    expect(
      [
        for (var n = 21; n <= 30; n++)
          if (qadrOdd(n)) n,
      ],
      [21, 23, 25, 27, 29],
    );
  });

  test('cases cochées par nuit, gardées et comptées', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('q.db');
    final store = await QadrStore.open(db);
    final night = qadrNight(day(23, 22), 0)!;
    await store.set(night.hYear, 21, QadrDeed.qiyam, true);
    await store.set(night.hYear, 23, QadrDeed.quran, true);
    await store.set(night.hYear, 23, QadrDeed.dhikr, true);
    await store.set(night.hYear, 22, QadrDeed.quran, true);
    await store.set(night.hYear, 22, QadrDeed.quran, false);
    expect(store.deeds(night.hYear, 23), {QadrDeed.quran, QadrDeed.dhikr});
    expect(store.nightsDone(night.hYear), 2);
    expect(store.progress(night).read, 2);
    expect(store.progress(night).total, night.total);
    // Autre année : rien.
    expect(store.nightsDone(night.hYear + 1), 0);

    final again = await QadrStore.open(db);
    expect(again.deeds(night.hYear, 21), {QadrDeed.qiyam});
    expect(again.nightsDone(night.hYear), 2);
  });

  test("du'a des dix dernières nuits : texte validé, sans « كريم »", () {
    expect(qadrDua, 'اللهم إنك عفو تحب العفو فاعف عني');
    expect(qadrDua.contains('كريم'), isFalse);
  });

  test('nuits d’un Ramadan à venir effacées, les autres gardées', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('qt.db');
    final store = await QadrStore.open(db);
    await store.set(1448, 21, QadrDeed.qiyam, true);
    await store.set(1447, 23, QadrDeed.quran, true);
    await store.clearYearsToCome((y) => y >= 1448);
    expect(store.nightsDone(1448), 0);
    expect(store.nightsDone(1447), 1);
    final again = await QadrStore.open(db);
    expect(again.nightsDone(1448), 0);
  });
}
