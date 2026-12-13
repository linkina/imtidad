import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

void main() {
  final text = loadQuran(hafsDocx);

  Iterable<int> page(int p) {
    final first = text.firstIndexOnPage(p);
    return [for (var i = 0; i < text.versesOnPage(p).length; i++) first + i];
  }

  test('un jour en pause ne casse pas la série', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('p.db');
    var now = DateTime(2026, 12, 10, 10);
    final store = await WirdStore.open(db, clock: () => now);
    await store.setGoal(WirdUnit.pages, 1);
    await store.recordRead(Riwaya.hafs, text, page(1)); // le 10

    // Le 11 manqué, le 12 lu : sans pause la série repart de 1.
    now = DateTime(2026, 12, 12, 10);
    await store.recordRead(Riwaya.hafs, text, page(2));
    expect(store.streak, 1);

    // Le 11 en pause : la série continue sans le compter.
    expect(store.pausableDays, contains(DateTime(2026, 12, 11)));
    expect(store.pausableDays, isNot(contains(DateTime(2026, 12, 12))));
    await store.setPaused(DateTime(2026, 12, 11), true);
    expect(store.isPaused(DateTime(2026, 12, 11)), isTrue);
    expect(store.streak, 2);

    // Aujourd'hui (le 13) en pause, rien lu : la série garde sa valeur.
    now = DateTime(2026, 12, 13, 10);
    await store.setPaused(DateTime(2026, 12, 13), true);
    expect(store.streak, 2);

    // Retirer la pause du 11 : la série se coupe à nouveau.
    await store.setPaused(DateTime(2026, 12, 11), false);
    expect(store.streak, 1);

    // La pause est gardée en base.
    final reopened = await WirdStore.open(db, clock: () => now);
    expect(reopened.isPaused(DateTime(2026, 12, 13)), isTrue);
    expect(reopened.isPaused(DateTime(2026, 12, 11)), isFalse);
  });

  test('seulement les 7 derniers jours peuvent être mis en pause', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('q.db');
    final store = await WirdStore.open(
      db,
      clock: () => DateTime(2026, 12, 20, 10),
    );
    final days = store.pausableDays;
    expect(days.first, DateTime(2026, 12, 20));
    expect(days.last, DateTime(2026, 12, 13));
    expect(days, hasLength(WirdStore.pauseWindow + 1));
  });

  test(
    'la série suit la lecture : un verset suffit, l\'objectif ne compte pas',
    () async {
      final db = await newDatabaseFactoryMemory().openDatabase('s.db');
      var now = DateTime(2026, 12, 12, 10);
      final store = await WirdStore.open(db, clock: () => now);
      await store.setGoal(WirdUnit.pages, 2);
      // Le 12 : un seul verset, loin de l'objectif de 2 pages.
      await store.recordRead(Riwaya.hafs, text, [0]);
      expect(store.streak, 1);
      expect(store.reachedOn(DateTime(2026, 12, 12)), isFalse);

      // Le 13 : objectif changé, rien lu encore. Hier compte toujours.
      now = DateTime(2026, 12, 13, 9);
      await store.setGoal(WirdUnit.juz, 1);
      expect(store.streak, 1);
      expect(store.pausableDays, isNot(contains(DateTime(2026, 12, 12))));

      // Un verset aujourd'hui : la série passe à 2.
      await store.recordRead(Riwaya.hafs, text, [1]);
      expect(store.streak, 2);
    },
  );
}
