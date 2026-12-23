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

  test('versets récités : en révision dès le lendemain, annulable', () async {
    final (store, _) = await open(DateTime(2026, 12, 12, 9));
    await store.completeSetup(r, text, const []);
    // Hors de la portion du jour : pas de « nouveaux versets ».
    final a = text.indexOf(64, 1);
    expect(await store.addRecited(r, text, [a, a + 1]), [a, a + 1]);
    expect(store.day(store.today)?.learned ?? 0, 0);
    expect(store.cards(r)[a]!.due, DateTime(2026, 12, 13));
    expect(store.plan(r, text).sabaq, isNotEmpty);
    // Déjà en révision : rien de plus.
    expect(await store.addRecited(r, text, [a, a + 1]), isEmpty);
    // Coché ensuite comme appris (cercle, saisie) : compté une seule fois.
    await store.markLearned(r, [a]);
    await store.markLearned(r, [a]);
    expect(store.day(store.today)!.learned, 1);
    // La portion du jour récitée est apprise, et le retrait l'annule.
    final portion = store.plan(r, text).sabaq;
    final added = await store.addRecited(r, text, portion);
    expect(store.day(store.today)!.learned, 1 + portion.length);
    expect(store.plan(r, text).sabaq, isEmpty);
    await store.removeRecited(r, added);
    expect(store.day(store.today)!.learned, 1);
    expect(store.plan(r, text).sabaq, portion);
    expect(store.cards(r).keys, [a, a + 1]);
  });

  test('versets ratés : gardés même « bien su », revus le lendemain', () async {
    final (store, setNow) = await open(DateTime(2026, 12, 12, 9));
    final a = text.indexOf(114, 1);
    final passage = [a, a + 1, a + 2];
    await store.markLearned(r, passage);
    await store.recordMissed(r, passage, {a + 1});
    await store.grade(r, text, passage, HifzGrade.good, journal: false);
    expect(store.errors(r).map((e) => e.index), [a + 1]);
    // Pas le jour même, puis chaque jour jusqu'à la correction.
    expect(store.errorsToReview(r), isEmpty);
    setNow(DateTime(2026, 12, 13, 0, 5));
    expect(store.errorsToReview(r).map((e) => e.index), [a + 1]);
    setNow(DateTime(2026, 12, 16, 9));
    expect(store.errorsToReview(r).map((e) => e.index), [a + 1]);
    // « À revoir » avec un autre verset raté : le premier verset, bien
    // récité, n'entre pas dans le journal, et a + 1 en sort.
    await store.recordMissed(r, passage, {a + 2});
    await store.grade(r, text, passage, HifzGrade.again, journal: false);
    expect(store.errors(r).map((e) => e.index), [a + 2]);
    await store.recordMissed(r, [a + 2], {});
    expect(store.errors(r), isEmpty);
  });

  test('dernière récitation : suite proposée', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('rec.db');
    var now = DateTime(2026, 12, 12, 9);
    var store = await HifzStore.open(db, clock: () => now);
    var n = 0;
    Future<void> recite(int first, int last, {int? next}) =>
        store.saveRecitation(
          HifzRecitation(
            id: '${n++}',
            riwaya: r,
            at: now = now.add(const Duration(minutes: 1)),
            first: first,
            last: last,
            next: next ?? last + 1,
            words: 10,
            wrong: {3},
          ),
        );
    final a = text.indexOf(9, 1);
    expect(store.continuation(r, text), isNull);
    // Interrompue : on reprend au verset où l'on s'est arrêté.
    await recite(a, a + 1, next: a + 1);
    expect(store.continuation(r, text), [a + 1]);
    // Reprise puis finie : la suite a la longueur du passage entier.
    await recite(a + 1, a + 1);
    expect(store.continuation(r, text), [a + 2, a + 3]);
    expect(store.lastRecitations(r), hasLength(2));
    // Refaite en entier : elle remplace les deux parties.
    await recite(a, a + 1);
    expect(store.lastRecitations(r), hasLength(1));
    // Pas plus loin que la fin de la sourate (6 versets).
    await recite(a, a + 3);
    expect(store.continuation(r, text), [a + 4, a + 5]);
    // Sourate finie : la suivante, dans l'ordre choisi.
    await recite(a + 4, a + 5);
    await store.setRhythm(order: HifzOrder.forward);
    expect(store.continuation(r, text)!.first, text.indexOf(10, 1));
    await store.setRhythm(order: HifzOrder.backward);
    expect(store.continuation(r, text), [
      text.indexOf(8, 1),
      text.indexOf(8, 2),
    ]);
    // Le lendemain, une nouvelle récitation remplace celles de la veille,
    // et tout est gardé après réouverture.
    now = DateTime(2026, 12, 13, 9);
    expect(store.lastRecitations(r), hasLength(2));
    await recite(text.indexOf(1, 5), text.indexOf(1, 6));
    store = await HifzStore.open(db, clock: () => now);
    final x = store.lastRecitations(r).single;
    expect((x.first, x.next), (text.indexOf(1, 5), text.indexOf(2, 1)));
    expect(x.wrong, {3});
    // Ordre inverse : rien après Al-Fatiha.
    expect(store.continuation(r, text), isNull);
    // Juz' entier dans l'ordre inverse : pas ses propres sourates.
    await recite(text.indexOf(78, 1), text.allVerses.length - 1);
    expect(store.continuation(r, text)!.first, text.indexOf(77, 1));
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

  test(
    'nouveau quiz : d\'autres versets, puis on repart le lendemain',
    () async {
      final (store, setNow) = await open(DateTime(2026, 12, 12, 9));
      final known = [for (var i = text.indexOf(108, 1); i < 684; i++) i];
      await store.completeSetup(r, text, known);
      Future<Set<int>> play(int seed) async {
        final quiz = buildQuiz(store, r, text, random: Random(seed));
        expect(quiz, hasLength(quizLength));
        for (final q in quiz) {
          // Une erreur du jour ne doit pas revenir aussitôt.
          await store.recordQuiz(r, q.index, correct: q != quiz.first);
        }
        await store.markQuizDone(r);
        return {for (final q in quiz) q.index};
      }

      expect(store.quizDoneToday(r), isFalse);
      final first = await play(1);
      expect(store.quizDoneToday(r), isTrue);
      expect(store.quizDoneToday(Riwaya.warsh), isFalse);
      final second = await play(2);
      expect(first.intersection(second), isEmpty);
      // 42 versets mémorisés : le troisième quiz complète avec des anciens.
      final third = await play(3);
      expect(third.difference({...first, ...second}), hasLength(12));
      setNow(DateTime(2026, 12, 13, 9));
      expect(store.quizDoneToday(r), isFalse);
      expect(store.quizAskedToday(r), isEmpty);
    },
  );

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
