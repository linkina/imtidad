import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

/// Premier jour (calculé) où la date hégirienne vaut [hMonth]/[hDay].
DateTime firstDayOf(int hMonth, int hDay, {DateTime? from}) {
  var d = from ?? DateTime(2027, 1, 1);
  while (true) {
    final h = HijriCalendar.fromDate(DateTime(d.year, d.month, d.day, 12));
    if (h.hMonth == hMonth && h.hDay == hDay) return d;
    d = DateTime(d.year, d.month, d.day + 1);
  }
}

void main() {
  final text = loadQuran(hafsDocx);
  final ramadan1 = firstDayOf(9, 1);
  final ramadan3 = DateTime(ramadan1.year, ramadan1.month, ramadan1.day + 2);

  test('le défi n\'apparaît que pendant Ramadan', () {
    final before = DateTime(ramadan1.year, ramadan1.month, ramadan1.day - 1);
    expect(ramadanDays(before, 0), isNull);
    expect(
      currentChallenges(before),
      isNot(contains(ChallengeId.ramadanKhatma)),
    );
    expect(
      currentChallenges(ramadan3.add(const Duration(hours: 10))),
      contains(ChallengeId.ramadanKhatma),
    );
    expect(ramadanDays(ramadan3.add(const Duration(hours: 10)), 0), [
      ramadan1,
      DateTime(ramadan1.year, ramadan1.month, ramadan1.day + 1),
      ramadan3,
    ]);
    expect(ChallengeId.ramadanKhatma.active, isTrue);
    expect(challengeOpen(ChallengeId.ramadanKhatma, ramadan3, 0), isTrue);
    expect(challengeOpen(ChallengeId.ramadanKhatma, before, 0), isFalse);
    // Le décalage manuel déplace le début du mois.
    expect(ramadanDays(ramadan1, 1)!.length, 2);
  });

  test('versets différents lus pendant Ramadan, sur toute la riwaya', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r.db');
    var now = DateTime(ramadan1.year, ramadan1.month, ramadan1.day - 1, 9);
    final store = await WirdStore.open(db, clock: () => now);
    // Lu la veille de Ramadan : ne compte pas.
    await store.recordRead(Riwaya.hafs, text, [0, 1, 2], advance: false);
    now = ramadan1.add(const Duration(hours: 9));
    await store.recordRead(Riwaya.hafs, text, [for (var i = 0; i < 10; i++) i]);
    now = ramadan3.add(const Duration(hours: 9));
    // Relire un verset ne compte qu'une fois.
    await store.recordRead(Riwaya.hafs, text, [5, 6, 10, 11], advance: false);

    final p = ramadanKhatmaProgress(
      store,
      Riwaya.hafs,
      text,
      ramadanDays(now, 0)!,
    );
    expect(p.total, text.verseCount);
    expect(p.read, 12);
    expect(p.done, isFalse);
  });
}
