import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/quiz/quiz_models.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('points : 10 par bonne réponse, jusqu\'à 5 de bonus', () {
    expect(answerPoints(false, const Duration(seconds: 20)), 0);
    expect(answerPoints(true, const Duration(seconds: 20)), 15);
    expect(answerPoints(true, const Duration(seconds: 10)), 12);
    expect(answerPoints(true, Duration.zero), 10);
    expect(maxQuizScore, 150);
  });

  test('périodes : jour, semaine (lundi), mois', () {
    final d = DateTime(2026, 12, 17); // jeudi
    expect(periodKey(QuizRhythm.daily, d), 'd2026-12-17');
    expect(periodKey(QuizRhythm.weekly, d), 'w2026-12-14');
    expect(weekKey(DateTime(2026, 12, 14)), 'w2026-12-14');
    expect(weekKey(DateTime(2026, 12, 20)), 'w2026-12-14');
    expect(monthKey(d), '2026-12');
  });

  test('hachage stable', () {
    expect(stableHash(''), 0x811c9dc5);
    expect(stableHash('a'), 0xe40c292c);
  });

  for (final riwaya in Riwaya.values) {
    test(
      'quiz ${riwaya.name} : mêmes questions pour tous, réponses justes',
      () async {
        final text = await QuranRepository().load(riwaya);
        final div = await QuranDivisions.load(riwaya, text);
        for (final level in QuizLevel.values) {
          for (var w = 0; w < 20; w++) {
            final seed = 'g1/w$w/${level.name}';
            final qs = generateQuiz(text, div, seed, level);
            expect(qs, hasLength(questionsPerQuiz));
            final again = generateQuiz(text, div, seed, level);
            expect(
              [for (final q in again) q.options],
              [for (final q in qs) q.options],
            );
            for (final q in qs) {
              expect(q.options.toSet(), hasLength(4));
              final right = q.options[q.answer];
              final refSura = text.allVerses[q.refVerse].sura;
              switch (q.kind) {
                case QuestionKind.suraOfVerse:
                  expect(right.sura, text.allVerses[q.verse!].sura);
                  expect(level.suras, contains(right.sura));
                case QuestionKind.nextVerse:
                  expect(right.verse, q.verse! + 1);
                  expect(
                    text.allVerses[q.verse! + 1].sura,
                    text.allVerses[q.verse!].sura,
                  );
                case QuestionKind.verseCount:
                  expect(right.number, text.suras[q.sura! - 1].verses.length);
                case QuestionKind.nextSura:
                  expect(right.sura, q.sura! + 1);
                case QuestionKind.suraNumber:
                  expect(right.number, q.sura);
                case QuestionKind.juzOfSura:
                  final first = text.indexOf(q.sura!, 1);
                  expect(
                    div!.juzStarts[right.number! - 1],
                    lessThanOrEqualTo(first),
                  );
                  if (right.number! < 30) {
                    expect(div.juzStarts[right.number!], greaterThan(first));
                  }
              }
              expect(refSura, greaterThanOrEqualTo(1));
            }
          }
        }
      },
    );
  }

  test('classement du cercle : somme des notes, membres actuels', () {
    final g = Group(
      id: 'g',
      name: 'F',
      code: 'ABCDEF',
      ownerUid: 'a',
      riwaya: 'hafs',
      round: 1,
      memberUids: const ['a', 'b', 'c'],
    );
    QuizScore s(String uid, int score, String p) => QuizScore(
      uid: uid,
      name: uid.toUpperCase(),
      period: p,
      week: 'w',
      month: 'm',
      score: score,
      done: true,
    );
    final rows = quizRanking([
      s('a', 100, 'd1'),
      s('b', 90, 'd1'),
      s('b', 40, 'd2'),
      s('c', 100, 'd1'),
      s('x', 150, 'd1'), // a quitté le cercle
    ], g);
    expect([for (final r in rows) r.uid], ['b', 'a', 'c']);
    expect(rows.first.score, 130);
    expect(rows.first.played, 2);
  });
}
