import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/ramadan/ramadan_wird.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';
import 'ramadan_khatma_test.dart' show firstDayOf;

void main() {
  final text = loadQuran(hafsDocx);
  final ramadan1 = firstDayOf(9, 1);
  DateTime day(int n) =>
      DateTime(ramadan1.year, ramadan1.month, ramadan1.day + n - 1, 10);

  test('la période couvre le mois de Ramadan, 29 ou 30 jours', () {
    final p = ramadanPeriod(day(5), 0)!;
    expect(p.day, 5);
    expect(p.start, ramadan1);
    final length = p.end.difference(p.start).inDays + 1;
    expect(length, anyOf(29, 30));
    expect(ramadanPeriod(day(0), 0), isNull);
    expect(ramadanPeriod(p.end.add(const Duration(days: 1)), 0), isNull);
  });

  test('question une fois par Ramadan, refus mémorisé', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r1.db');
    final wird = await RamadanWird.open(db);
    final p = ramadanPeriod(day(1), 0)!;
    expect(wird.needsQuestion(p), isTrue);
    expect(wird.needsQuestion(null), isFalse);
    await wird.decline(p);
    expect(wird.needsQuestion(p), isFalse);
    expect(wird.active(p), isFalse);
    // Rouvert : la réponse est gardée.
    final again = await RamadanWird.open(db);
    expect(again.needsQuestion(p), isFalse);
  });

  test('la lecture avance sa propre position et compte les khatmas', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r2.db');
    final wird = await RamadanWird.open(db);
    final p = ramadanPeriod(day(1), 0)!;
    await wird.start(p, 2, Riwaya.hafs);
    expect(wird.active(p), isTrue);
    expect(wird.position, 0);

    await wird.advance(text, [0, 1, 2, 3, 4, 5, 6], now: day(1));
    expect(wird.position, 7);
    // Relire plus haut ne recule pas.
    await wird.advance(text, [2], now: day(1));
    expect(wird.position, 7);

    // Fin du Coran : une khatma, retour au début.
    await wird.advance(text, [text.verseCount - 1], now: day(2));
    expect(wird.completed, 1);
    expect(wird.position, 0);
    expect(wird.khatmasDone(text), 1);

    // Changer l'objectif garde la lecture.
    await wird.setGoal(3);
    expect(wird.goal, 3);
    expect(wird.completed, 1);
  });

  test('objectif du jour selon le nombre de khatmas', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r3.db');
    final wird = await RamadanWird.open(db);
    final p = ramadanPeriod(day(1), 0)!;
    await wird.start(p, 1, Riwaya.hafs);
    final one = wird.today(text, p, day(1));
    final three = wird.withGoal(3).today(text, p, day(1));
    expect(one.read, 0);
    expect(three.goal, greaterThan(one.goal * 2.5));
    // L'aperçu ne change pas l'objectif enregistré.
    expect(wird.goal, 1);
    expect(one.goal, RamadanWird.previewPages(text, p, 1, day(1)));

    // Lire ne change pas l'objectif du jour, et compte dans « lu ».
    final firstPage = [
      for (var i = 0; i < text.verseCount; i++)
        if (text.allVerses[i].page <= 2) i,
    ];
    await wird.advance(text, firstPage, now: day(1));
    final after = wird.today(text, p, day(1));
    expect(after.goal, one.goal);
    expect(after.read, closeTo(2, 0.01));
    // Le lendemain, l'objectif est recalculé depuis la nouvelle position.
    expect(
      wird.today(text, p, day(2)).goal,
      khatmaDailyPages(
        remainingPages: remainingPages(text, wird.position),
        today: day(2),
        end: p.end,
      ),
    );
  });
}
