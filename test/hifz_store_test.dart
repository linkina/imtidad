import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/hifz/hifz_quiz.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:sembast/sembast_memory.dart';

/// Texte de test (pas du Coran) : 114 sourates de 6 versets, 3 versets par
/// page.
QuranText fakeText() {
  var page = 1, onPage = 0;
  return QuranText([
    for (var s = 1; s <= 114; s++)
      Sura(
        number: s,
        headers: ['t$s'],
        verses: [
          for (var v = 1; v <= 6; v++)
            () {
              if (onPage == 3) {
                page++;
                onPage = 0;
              }
              onPage++;
              return Verse(
                sura: s,
                number: v,
                text: 'a$s b$v c$s d$v e$s$v f g',
                endMarker: ' ($v)',
                page: page,
              );
            }(),
        ],
      ),
  ]);
}

void main() {
  final text = fakeText();
  const r = Riwaya.hafs;

  Future<(HifzStore, void Function(DateTime))> open(DateTime start) async {
    final db = await newDatabaseFactoryMemory().openDatabase('h.db');
    var now = start;
    final store = await HifzStore.open(db, clock: () => now);
    return (store, (DateTime d) => now = d);
  }

  test('nouvelle portion : de la fin, sans changer de sourate', () async {
    final (store, _) = await open(DateTime(2026, 12, 12, 9));
    await store.setRhythm(newPerDay: 4, reviewPages: 1);
    // De la fin : An-Nas (114) d'abord, du verset 1 au verset 4.
    final first = text.indexOf(114, 1);
    expect(store.nextNew(r, text), [first, first + 1, first + 2, first + 3]);
    await store.markLearned(r, [first, first + 1, first + 2, first + 3]);
    // Il reste 2 versets dans la sourate : la portion s'arrête là.
    expect(store.nextNew(r, text), [first + 4, first + 5]);
    // La portion du jour est faite.
    expect(store.plan(r, text).sabaq, isEmpty);
    await store.setRhythm(order: HifzOrder.forward);
    expect(store.nextNew(r, text).first, 0);
  });

  test('révision espacée et plan du lendemain', () async {
    final (store, setNow) = await open(DateTime(2026, 12, 12, 9));
    await store.setRhythm(newPerDay: 3, reviewPages: 2);
    final a = text.indexOf(114, 1);
    await store.markLearned(r, [a, a + 1, a + 2]);
    // Rien à réviser le jour même.
    expect(store.plan(r, text).reviewCount, 0);
    // Le lendemain : révision récente (sabqi) du passage appris.
    expect(store.plan(r, text, on: DateTime(2026, 12, 13)).sabqi, [
      [a, a + 1, a + 2],
    ]);
    setNow(DateTime(2026, 12, 13, 9));
    await store.grade(r, text, [a, a + 1, a + 2], HifzGrade.good);
    expect(store.cards(r)[a]!.box, 2);
    expect(store.cards(r)[a]!.due, DateTime(2026, 12, 15));
    expect(store.day(DateTime(2026, 12, 13))!.reviewedPages, closeTo(1, 1e-9));
    // « À revoir » : retour le lendemain et entrée dans le journal.
    await store.grade(r, text, [a], HifzGrade.again);
    expect(store.cards(r)[a]!.box, 1);
    expect(store.hasError(r, a), isTrue);
    await store.recordQuiz(r, a, correct: true);
    expect(store.hasError(r, a), isFalse);
    expect(store.streak, 2);
  });

  test('versets ratés : gardés même « bien su », revus le lendemain', () async {
    final (store, setNow) = await open(DateTime(2026, 12, 12, 9));
    final a = text.indexOf(114, 1);
    final passage = [a, a + 1, a + 2];
    await store.markLearned(r, passage);
    await store.grade(r, text, passage, HifzGrade.good, missed: {a + 1});
    expect(store.errors(r).map((e) => e.index), [a + 1]);
    // Pas le jour même, puis chaque jour jusqu'à la correction.
    expect(store.errorsToReview(r), isEmpty);
    setNow(DateTime(2026, 12, 13, 0, 5));
    expect(store.errorsToReview(r).map((e) => e.index), [a + 1]);
    setNow(DateTime(2026, 12, 16, 9));
    expect(store.errorsToReview(r).map((e) => e.index), [a + 1]);
    // « À revoir » avec un autre verset raté : le premier verset, bien
    // récité, n'entre pas dans le journal, et a + 1 en sort.
    await store.grade(r, text, passage, HifzGrade.again, missed: {a + 2});
    expect(store.errors(r).map((e) => e.index), [a + 2]);
    await store.grade(r, text, [a + 2], HifzGrade.good, missed: {});
    expect(store.errors(r), isEmpty);
  });

  test('versets déjà sus : révision étalée, manzil', () async {
    final (store, _) = await open(DateTime(2026, 12, 12, 9));
    await store.setRhythm(reviewPages: 1);
    // Sourates 113 et 114 : 12 versets = 4 pages.
    final known = [for (var i = text.indexOf(113, 1); i < 684; i++) i];
    await store.completeSetup(r, text, known);
    expect(store.isSetUp(r), isTrue);
    expect(store.memorizedCount(r), 12);
    final dues = {for (final c in store.cards(r).values) c.due};
    expect(dues.length, 4);
    // Dans 40 jours, tout est dû et classé en révision ancienne.
    final p = store.plan(r, text, on: DateTime(2027, 1, 21));
    expect(p.sabqi, isEmpty);
    expect(p.manzil.expand((x) => x).length, 3);
  });

  test('quiz : 15 questions, réponses tirées du texte', () async {
    final (store, _) = await open(DateTime(2026, 12, 12, 9));
    final known = [for (var i = text.indexOf(110, 1); i < 684; i++) i];
    await store.completeSetup(r, text, known);
    final quiz = buildQuiz(store, r, text, random: Random(1));
    expect(quiz, hasLength(quizLength));
    expect(quiz.map((q) => q.kind).toSet(), QuizKind.values.toSet());
    for (final q in quiz) {
      expect(q.options.toSet(), hasLength(4));
      final v = text.allVerses[q.index];
      switch (q.kind) {
        case QuizKind.complete:
          expect(
            '${q.prompt.replaceAll(' …', '')} ${q.options[q.answer]}',
            v.text,
          );
        case QuizKind.next:
          expect(q.options[q.answer], text.allVerses[q.index + 1].text);
        case QuizKind.sura:
          expect(q.prompt, v.text);
      }
    }
  });
}
