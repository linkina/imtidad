import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/siyam/siyam_store.dart' show hijriOf;
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

void main() {
  final text = loadQuran(hafsDocx);

  // 10/12/2026 est un jeudi, 11/12 un vendredi.
  final thursdayNoon = DateTime(2026, 12, 10, 12);
  final thursdayEvening = DateTime(2026, 12, 10, 20);
  final friday = DateTime(2026, 12, 11, 15);
  final saturday = DateTime(2026, 12, 12, 10);

  // Décembre 2026 tombe en Rajab : le tasbih des mois sacrés est testé à part.
  List<ChallengeId> current(DateTime t) => [
    for (final id in currentChallenges(t))
      if (id != ChallengeId.sacredTasbih) id,
  ];

  test('les défis apparaissent au bon moment', () {
    expect(current(thursdayNoon), isEmpty);
    expect(current(thursdayEvening), [
      ChallengeId.kahf,
      ChallengeId.mulk,
      ChallengeId.salawat,
    ]);
    // Al-Mulk : de 20 h à 2 h du matin seulement.
    expect(current(DateTime(2026, 12, 12, 1, 59)), [ChallengeId.mulk]);
    expect(current(DateTime(2026, 12, 12, 2)), isEmpty);
    expect(current(DateTime(2026, 12, 10, 19, 59)), [
      ChallengeId.kahf,
      ChallengeId.salawat,
    ]);
    expect(current(friday), [ChallengeId.kahf, ChallengeId.salawat]);
    expect(current(saturday), isEmpty);
    expect(current(DateTime(2026, 12, 12, 1)), [ChallengeId.mulk]);
    expect(challengeDays(ChallengeId.mulk, DateTime(2026, 12, 12, 1)), [
      DateTime(2026, 12, 11),
      DateTime(2026, 12, 12),
    ]);
  });

  test('tasbih des mois sacrés : ouvert en Rajab, une période par saison', () {
    DateTime day(int month, int d, DateTime from) {
      for (var i = 0; i < 400; i++) {
        final t = DateTime(from.year, from.month, from.day + i, 12);
        final h = hijriOf(t, 0);
        if (h.hMonth == month && h.hDay == d) return t;
      }
      throw StateError('introuvable');
    }

    final start = DateTime(2027, 1, 1);
    final rajab = day(7, 10, start);
    expect(currentChallenges(rajab), contains(ChallengeId.sacredTasbih));
    expect(challengeOpen(ChallengeId.sacredTasbih, rajab, 0), isTrue);
    final shaban = day(8, 10, start);
    expect(challengeOpen(ChallengeId.sacredTasbih, shaban, 0), isFalse);
    expect(
      currentChallenges(shaban),
      isNot(contains(ChallengeId.sacredTasbih)),
    );
    for (final m in [11, 12, 1]) {
      expect(monthTasbihOpen(day(m, 15, start), 0), isTrue);
    }
    // Dhul-Qa'da, Dhul-Hijja et le Muharram suivant : une seule période.
    final qada = day(11, 15, start);
    final muharram = day(1, 15, qada);
    expect(monthTasbihPeriod(muharram, 0), monthTasbihPeriod(qada, 0));
    expect(monthTasbihPeriod(rajab, 0), isNot(monthTasbihPeriod(qada, 0)));
  });

  test('Al-Kahf : jeudi soir et vendredi comptent ensemble', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('c.db');
    var now = thursdayEvening;
    final store = await WirdStore.open(db, clock: () => now);
    final kahf = text.suras[17];
    final first = text.indexOf(18, kahf.verses.first.number);
    final half = kahf.verses.length ~/ 2;

    await store.recordRead(Riwaya.hafs, text, [
      for (var i = 0; i < half; i++) first + i,
    ], advance: false);
    expect(store.position(Riwaya.hafs), 0, reason: 'le wird ne bouge pas');

    now = friday;
    // Un verset d'une autre sourate ne compte pas.
    await store.recordRead(Riwaya.hafs, text, [
      for (var i = half; i < kahf.verses.length; i++) first + i,
      first + kahf.verses.length,
    ], advance: false);
    final p = challengeProgress(
      ChallengeId.kahf,
      store,
      Riwaya.hafs,
      text,
      challengeDays(ChallengeId.kahf, now)!,
    );
    expect(p.total, kahf.verses.length);
    expect(p.read, kahf.verses.length);
    expect(p.done, isTrue);

    final warsh = challengeProgress(
      ChallengeId.kahf,
      store,
      Riwaya.warsh,
      loadQuran(warshDocx),
      challengeDays(ChallengeId.kahf, now)!,
    );
    expect(warsh.read, 0, reason: 'chaque riwaya a ses propres lectures');
  });

  test('statistiques : temps de lecture et périodes', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('s.db');
    var now = DateTime(2026, 12, 1, 9);
    final store = await WirdStore.open(db, clock: () => now);
    await store.addReadingTime(const Duration(minutes: 5));
    await store.recordRead(Riwaya.hafs, text, [0, 1, 2]);
    now = DateTime(2026, 12, 11, 9);
    await store.addReadingTime(const Duration(minutes: 2));
    await store.recordRead(Riwaya.hafs, text, [3]);
    expect(store.totals(StatsPeriod.today).verses, 1);
    expect(store.totals(StatsPeriod.today).seconds, 120);
    expect(store.totals(StatsPeriod.week).verses, 1);
    expect(store.totals(StatsPeriod.month).verses, 4);
    expect(store.totals(StatsPeriod.all).seconds, 420);
  });
}
