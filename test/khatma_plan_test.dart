import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

void main() {
  final text = loadQuran(hafsDocx);

  Future<(WirdStore, void Function(DateTime))> open() async {
    final db = await newDatabaseFactoryMemory().openDatabase('k.db');
    var now = DateTime(2026, 12, 12, 9);
    final store = await WirdStore.open(db, clock: () => now);
    return (store, (DateTime d) => now = d);
  }

  Iterable<int> pages(int from, int to) => [
    for (
      var i = text.firstIndexOnPage(from);
      i < text.firstIndexOnPage(to + 1);
      i++
    )
      i,
  ];

  test('jours restants, aujourd\'hui compris', () {
    final today = DateTime(2026, 12, 12, 23);
    expect(khatmaDaysLeft(today, DateTime(2026, 12, 12)), 1);
    expect(khatmaDaysLeft(today, DateTime(2027, 1, 10)), 30);
    expect(khatmaDaysLeft(today, DateTime(2026, 12, 11)), 0);
    // Passage à l'heure d'été sans effet sur le décompte.
    expect(khatmaDaysLeft(DateTime(2027, 3, 27), DateTime(2027, 3, 29)), 3);
  });

  test('pages par jour arrondies à la page supérieure, au moins 1', () {
    final today = DateTime(2026, 12, 12);
    double daily(double pages, DateTime end) =>
        khatmaDailyPages(remainingPages: pages, today: today, end: end);
    expect(daily(604, DateTime(2027, 1, 10)), 21); // 20,13 → 21
    expect(daily(600, DateTime(2027, 1, 10)), 20);
    expect(daily(0.3, DateTime(2027, 1, 10)), 1);
    expect(daily(12, DateTime(2026, 12, 1)), 12, reason: 'date passée');
  });

  test('le Coran entier compte autant de pages que le mushaf', () {
    expect(remainingPages(text, 0), closeTo(text.pageCount, 1e-6));
    expect(
      remainingPages(text, text.firstIndexOnPage(text.pageCount)),
      closeTo(1, 1e-6),
    );
  });

  test(
    'finir en 30 jours fixe un objectif en pages, recalculé chaque jour',
    () async {
      final (store, setNow) = await open();
      await store.setGoal(WirdUnit.verses, 10);
      await store.setPlan(Riwaya.hafs, DateTime(2027, 1, 10), text);
      expect(store.unit, WirdUnit.pages);
      expect(store.amount, (text.pageCount / 30 - 1e-6).ceilToDouble());
      expect(store.planDaysLeft, 30);
      expect(store.planNeedsRefresh, isFalse);

      // Lire plus que prévu aujourd'hui ne change pas l'objectif du jour.
      final goal = store.amount;
      await store.recordRead(Riwaya.hafs, text, pages(1, 40));
      await store.refreshPlan(text);
      expect(store.amount, goal);

      // Le lendemain, l'objectif baisse : il reste moins à lire.
      setNow(DateTime(2026, 12, 13, 8));
      expect(store.planNeedsRefresh, isTrue);
      await store.refreshPlan(text);
      final left = remainingPages(text, store.position(Riwaya.hafs));
      expect(store.amount, (left / 29 - 1e-6).ceilToDouble());
      expect(store.amount, lessThan(goal));
    },
  );

  test('un objectif plus haut le lendemain ne casse pas la série', () async {
    final (store, setNow) = await open();
    await store.setPlan(Riwaya.hafs, DateTime(2026, 12, 21), text);
    final first = store.amount;
    await store.recordRead(Riwaya.hafs, text, pages(1, first.toInt()));
    expect(store.streak, 1);

    // Trois jours sans lire : l'objectif monte, mais le 12 reste réussi.
    setNow(DateTime(2026, 12, 15, 9));
    await store.refreshPlan(text);
    expect(store.amount, greaterThan(first));
    expect(store.reachedOn(DateTime(2026, 12, 12)), isTrue);
  });

  test('un objectif choisi à la main arrête le planificateur', () async {
    final (store, _) = await open();
    await store.setPlan(Riwaya.hafs, DateTime(2027, 1, 10), text);
    await store.setGoal(WirdUnit.juz, 1);
    expect(store.planEnd, isNull);
    expect(store.unit, WirdUnit.juz);
    expect(store.amount, 1);
  });

  test('khatma terminée et date dépassée', () async {
    final (store, setNow) = await open();
    await store.setPlan(Riwaya.hafs, DateTime(2026, 12, 14), text);
    final goal = store.amount;

    setNow(DateTime(2026, 12, 20, 9));
    expect(store.planDaysLeft, 0);
    expect(store.planNeedsRefresh, isFalse);
    await store.refreshPlan(text);
    expect(store.amount, goal, reason: 'objectif inchangé après la date');

    await store.recordRead(Riwaya.hafs, text, [text.allVerses.length - 1]);
    expect(store.planDone, isTrue);
  });
}
