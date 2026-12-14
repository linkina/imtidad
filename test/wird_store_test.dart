import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/bookmarks.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

void main() {
  final text = loadQuran(hafsDocx);

  Future<(WirdStore, DateTime Function(DateTime))> open() async {
    final db = await newDatabaseFactoryMemory().openDatabase('w.db');
    var now = DateTime(2026, 12, 11, 10);
    final store = await WirdStore.open(db, clock: () => now);
    return (store, (DateTime d) => now = d);
  }

  Iterable<int> page(int p) {
    final first = text.firstIndexOnPage(p);
    return [for (var i = 0; i < text.versesOnPage(p).length; i++) first + i];
  }

  test('une page lue compte pour une page, sans doublon', () async {
    final (store, _) = await open();
    await store.recordRead(Riwaya.hafs, text, page(2));
    await store.recordRead(Riwaya.hafs, text, page(2));
    expect(store.today.pages, closeTo(1, 1e-9));
    expect(store.today.verses, text.versesOnPage(2).length);
    expect(store.today.hasanat, greaterThan(0));
    expect(store.position(Riwaya.hafs), text.firstIndexOnPage(3));
  });

  test('saisie manuelle pour un jour passé, sans doublon', () async {
    final (store, _) = await open();
    final yesterday = DateTime(2026, 12, 10);
    await store.recordRead(Riwaya.hafs, text, page(5), on: yesterday);
    expect(store.today.verses, 0);
    expect(store.day(yesterday)!.pages, closeTo(1, 1e-9));
    expect(
      store.alreadyCounted(Riwaya.hafs, yesterday, page(5)),
      page(5).length,
    );
    expect(store.alreadyCounted(Riwaya.hafs, yesterday, page(6)), 0);
    expect(store.position(Riwaya.hafs), text.firstIndexOnPage(6));
  });

  test('verset par verset est l\'affichage par défaut', () async {
    final (store, _) = await open();
    expect(store.versePerVerse, isTrue);
    await store.setVersePerVerse(false);
    expect(store.versePerVerse, isFalse);
  });

  test('objectif, série de jours et khatma', () async {
    final (store, setNow) = await open();
    await store.setGoal(WirdUnit.pages, 1);
    await store.recordRead(Riwaya.hafs, text, page(1));
    expect(store.todayRatio, 1);
    expect(store.streak, 1);

    setNow(DateTime(2026, 12, 12, 9));
    expect(store.todayRatio, 0);
    expect(store.streak, 1, reason: 'hier compte encore');
    await store.recordRead(Riwaya.hafs, text, page(2));
    expect(store.streak, 2);

    expect(store.streakDates, [
      DateTime(2026, 12, 12),
      DateTime(2026, 12, 11),
    ], reason: 'les jours de la série, du plus récent au plus ancien');

    setNow(DateTime(2026, 12, 14, 9));
    expect(store.streak, 0, reason: 'un jour manqué');
    expect(store.streakDates, isEmpty);

    final last = text.allVerses.length - 1;
    await store.recordRead(Riwaya.hafs, text, [last]);
    expect(store.khatmas(Riwaya.hafs), 1);
    expect(store.position(Riwaya.hafs), 0);
  });

  test('le juz\' entier vaut 1 juz\' et 2 hizb', () async {
    final (store, _) = await open();
    final all = [for (var i = 0; i < text.allVerses.length; i++) i];
    await store.recordRead(Riwaya.hafs, text, all, advance: false);
    expect(store.today.juz, closeTo(30, 1e-6));
    expect(store.today.amountIn(WirdUnit.hizb), closeTo(60, 1e-6));
    expect(store.today.pages, closeTo(604, 1e-6));
  });

  test('les données restent après réouverture', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r.db');
    final a = await WirdStore.open(db);
    await a.setGoal(WirdUnit.verses, 20);
    await a.recordRead(Riwaya.warsh, loadQuran(warshDocx), [0, 1, 2]);
    final b = await WirdStore.open(db);
    expect(b.unit, WirdUnit.verses);
    expect(b.amount, 20);
    expect(b.position(Riwaya.warsh), 3);
    expect(b.today.verses, 3);

    final marks = await BookmarkStore.open(db);
    await marks.toggle(Riwaya.hafs, 2, 255);
    expect((await BookmarkStore.open(db)).contains(Riwaya.hafs, 2, 255), true);
    await marks.toggle(Riwaya.hafs, 2, 255);
    expect((await BookmarkStore.open(db)).forRiwaya(Riwaya.hafs), isEmpty);
  });
}
