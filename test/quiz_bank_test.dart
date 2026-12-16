import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/groups_store.dart';
import 'package:imtidad/src/groups/quiz/question_editor.dart';
import 'package:imtidad/src/groups/quiz/quiz_models.dart';
import 'package:imtidad/src/groups/quiz/quiz_screen.dart';
import 'package:imtidad/src/groups/quiz/written_question.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

// Questions fictives pour les tests : aucun contenu religieux.
WrittenQuestion q(
  String text, {
  QuizTheme theme = QuizTheme.sira,
  QuizLevel level = QuizLevel.beginner,
  String lang = 'fr',
  QuestionStatus status = QuestionStatus.validated,
  String reference = 'Livre test, p. 1',
}) => WrittenQuestion(
  text: text,
  options: const ['A', 'B', 'C'],
  answer: 1,
  reference: reference,
  theme: theme,
  level: level,
  lang: lang,
  status: status,
);

Widget app(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Future<Group> newGroup(MemoryGroupBackend b) => b.create(
  name: 'Famille',
  riwaya: 'hafs',
  memberName: 'Amina',
  pace: Pace.juz,
  total: 30,
  startDay: DateTime.now(),
);

void main() {
  group('question écrite', () {
    test('vérification de la saisie', () {
      expect(q('Question ?').check(needReference: true), isNull);
      expect(
        q('Question ?', reference: '').check(needReference: true),
        QuestionProblem.reference,
      );
      expect(q('Question ?', reference: '').check(needReference: false), null);
      expect(q('  ').check(needReference: false), QuestionProblem.noText);
      expect(
        const WrittenQuestion(
          text: 'x',
          options: ['A'],
          answer: 0,
        ).check(needReference: false),
        QuestionProblem.options,
      );
      expect(
        const WrittenQuestion(
          text: 'x',
          options: ['A', 'A '],
          answer: 0,
        ).check(needReference: false),
        QuestionProblem.duplicate,
      );
      expect(
        const WrittenQuestion(
          text: 'x',
          options: ['A', ''],
          answer: 0,
        ).check(needReference: false),
        QuestionProblem.options,
      );
      expect(
        const WrittenQuestion(
          text: 'x',
          options: ['A', 'B'],
          answer: 2,
        ).check(needReference: false),
        QuestionProblem.answer,
      );
    });

    test('aller-retour par la base', () {
      final w = q('Question ?', theme: QuizTheme.fiqh, lang: 'ar');
      final back = WrittenQuestion.fromMap('id1', w.toBankMap());
      expect(back.id, 'id1');
      expect(back.text, w.text);
      expect(back.options, w.options);
      expect(back.answer, 1);
      expect(back.theme, QuizTheme.fiqh);
      expect(back.lang, 'ar');
      expect(back.validated, isTrue);
      // Une question de cercle n'a pas de langue.
      expect(WrittenQuestion.fromMap('c', w.toCircleMap()).lang, '');
    });

    test('questions de la banque qui conviennent au cercle', () {
      final all = [
        q('1').copyWith(id: '1'),
        q('2', theme: QuizTheme.fiqh).copyWith(id: '2'),
        q('3', lang: 'ar').copyWith(id: '3'),
        q('4', level: QuizLevel.advanced).copyWith(id: '4'),
        q('5', status: QuestionStatus.draft).copyWith(id: '5'),
        q('6').copyWith(id: '6', reported: true),
      ];
      List<String> ids(String theme, QuizLevel level) => [
        for (final w in bankCandidates(
          all,
          theme: theme,
          lang: 'fr',
          level: level,
        ))
          w.id,
      ];
      expect(ids(quizThemeAll, QuizLevel.beginner), ['1', '2']);
      expect(ids('sira', QuizLevel.beginner), ['1']);
      expect(ids(quizThemeAll, QuizLevel.advanced), ['1', '2', '4']);
    });

    test('tirage stable, au plus 10 questions', () {
      final ids = [for (var i = 0; i < 30; i++) 'q$i'];
      final a = pickQuestionIds(ids, 'g/p1');
      expect(a, hasLength(questionsPerQuiz));
      expect(a.toSet(), hasLength(questionsPerQuiz));
      expect(pickQuestionIds(ids.reversed, 'g/p1'), a);
      expect(pickQuestionIds(ids, 'g/p2'), isNot(a));
      expect(pickQuestionIds(['x', 'y'], 's'), unorderedEquals(['x', 'y']));
    });

    test('sens d\'écriture du texte saisi', () {
      expect(textDirectionOf('Qui ?'), TextDirection.ltr);
      expect(textDirectionOf('« من ؟ »'), TextDirection.rtl);
      expect(textDirectionOf('123'), TextDirection.ltr);
    });

    test('identifiant de la série figée', () {
      expect(
        quizSetId('w2026-12-14', QuizSource.bank, 'sira', 'fr'),
        'w2026-12-14_bank_sira_fr',
      );
      expect(
        quizSetId('d2026-12-16', QuizSource.circle, 'all', 'fr'),
        'd2026-12-16_circle',
      );
    });
  });

  group('cercle', () {
    test('réglages du quiz enregistrés et relus', () async {
      final b = MemoryGroupBackend(uid: 'a');
      final g = await newGroup(b);
      expect(g.quizSource, 'quran');
      await b.setQuizSettings(g, (
        rhythm: QuizRhythm.daily,
        level: QuizLevel.medium,
        source: QuizSource.bank,
        theme: 'fiqh',
        lang: 'ar',
      ));
      final g2 = Group.fromMap(g.id, b.groups[g.id]!.toMap());
      expect(g2.quizRhythm, 'daily');
      expect(g2.quizLevel, 'medium');
      expect(g2.quizSource, 'bank');
      expect(g2.quizTheme, 'fiqh');
      expect(g2.quizLang, 'ar');
      expect(quizLangOf(g2), 'ar');
      expect(quizLangOf(g), 'fr');
    });

    test('question signalée retirée, remise après relecture', () async {
      final b = MemoryGroupBackend(uid: 'a');
      final id = await b.saveBankQuestion(q('Q ?'));
      await b.flagBankQuestion(id);
      expect(b.bank[id]!.reported, isTrue);
      expect(
        bankCandidates(
          await b.validatedBank('fr'),
          theme: quizThemeAll,
          lang: 'fr',
          level: QuizLevel.advanced,
        ),
        isEmpty,
      );
      await b.saveBankQuestion(b.bank[id]!);
      expect(b.bank[id]!.reported, isFalse);
    });

    test('la première série figée est gardée', () async {
      final b = MemoryGroupBackend(uid: 'a');
      final g = await newGroup(b);
      expect(await b.quizSet(g, 's', () => ['1', '2']), ['1', '2']);
      expect(await b.quizSet(g, 's', () => ['3']), ['1', '2']);
    });
  });

  group('écrans', () {
    setUp(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('b.db');
      groupsStore = await GroupsStore.open(db);
    });

    testWidgets('quiz de la banque : partie complète avec la source', (
      t,
    ) async {
      t.view.physicalSize = const Size(1080, 6000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final b = MemoryGroupBackend(uid: 'a');
      var g = await newGroup(b);
      await b.setQuizSettings(g, (
        rhythm: QuizRhythm.weekly,
        level: QuizLevel.beginner,
        source: QuizSource.bank,
        theme: 'sira',
        lang: 'fr',
      ));
      g = b.groups[g.id]!;
      for (final text in ['Q1 ?', 'Q2 ?', 'Q3 ?']) {
        await b.saveBankQuestion(q(text));
      }
      // Pas du bon thème : jamais tirée.
      await b.saveBankQuestion(q('Autre ?', theme: QuizTheme.fiqh));

      await t.pumpWidget(
        app(QuizPlayScreen(backend: b, group: g, period: 'p1')),
      );
      await t.pump();
      await t.pump();
      expect(find.text('Question 1 / 3'), findsOneWidget);
      expect(find.text('Autre ?'), findsNothing);
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('B'));
        await t.pump();
        expect(find.text('Bonne réponse !'), findsOneWidget);
        expect(find.text('Source : Livre test, p. 1'), findsOneWidget);
        expect(find.textContaining('non relue par Imtidad'), findsNothing);
        await t.tap(find.text(i == 2 ? 'Voir ma note' : 'Question suivante'));
        await t.pump();
      }
      final score = b.quizOf[g.id]!['p1_a']!;
      expect(score.done, isTrue);
      expect(score.correct, 3);
      expect(score.score, greaterThanOrEqualTo(30));
      expect(find.text('3 bonnes réponses sur 3'), findsOneWidget);
      expect(b.quizSets[g.id]!.keys, ['p1_bank_sira_fr']);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('pas assez de questions du cercle : essai non compté', (
      t,
    ) async {
      final b = MemoryGroupBackend(uid: 'a');
      var g = await newGroup(b);
      await b.setQuizSettings(g, (
        rhythm: QuizRhythm.weekly,
        level: QuizLevel.beginner,
        source: QuizSource.circle,
        theme: 'all',
        lang: 'fr',
      ));
      g = b.groups[g.id]!;
      await b.saveCircleQuestion(g, q('Q1 ?'));
      await t.pumpWidget(
        app(QuizPlayScreen(backend: b, group: g, period: 'p1')),
      );
      await t.pump();
      await t.pump();
      expect(
        find.text("Le cercle n'a pas encore assez de questions écrites."),
        findsOneWidget,
      );
      expect(b.quizOf[g.id], isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('quiz du cercle : mention « non relue »', (t) async {
      t.view.physicalSize = const Size(1080, 6000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final b = MemoryGroupBackend(uid: 'a');
      var g = await newGroup(b);
      await b.setQuizSettings(g, (
        rhythm: QuizRhythm.daily,
        level: QuizLevel.beginner,
        source: QuizSource.circle,
        theme: 'all',
        lang: 'fr',
      ));
      g = b.groups[g.id]!;
      for (final text in ['Q1 ?', 'Q2 ?', 'Q3 ?']) {
        await b.saveCircleQuestion(g, q(text, reference: ''));
      }
      await t.pumpWidget(
        app(QuizPlayScreen(backend: b, group: g, period: 'p1')),
      );
      await t.pump();
      await t.pump();
      await t.tap(find.text('A'));
      await t.pump();
      expect(find.text("Ce n'est pas la bonne réponse."), findsOneWidget);
      expect(find.textContaining('non relue par Imtidad'), findsOneWidget);
      expect(find.textContaining('Source :'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('saisie : la source est obligatoire dans la banque', (t) async {
      t.view.physicalSize = const Size(1080, 4000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      WrittenQuestion? saved;
      await t.pumpWidget(
        app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  saved = await Navigator.of(context).push<WrittenQuestion>(
                    MaterialPageRoute(
                      builder: (_) => const QuestionEditorScreen(
                        bank: true,
                        authorName: 'Testeuse',
                      ),
                    ),
                  );
                },
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('ouvrir'));
      await t.pumpAndSettle();
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Question test ?');
      await t.enterText(fields.at(1), 'Un');
      await t.enterText(fields.at(2), 'Deux');
      await t.enterText(fields.at(3), 'Trois');
      await t.tap(find.text('Enregistrer'));
      await t.pump();
      expect(find.text('Indique la source.'), findsOneWidget);
      expect(saved, isNull);

      await t.enterText(fields.at(4), 'Livre test, p. 2');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(saved, isNotNull);
      expect(saved!.options, ['Un', 'Deux', 'Trois']);
      expect(saved!.answer, 0);
      expect(saved!.status, QuestionStatus.draft);
      expect(saved!.authorName, 'Testeuse');
      expect(saved!.lang, 'fr');
      await t.pump(const Duration(seconds: 5));
    });
  });
}
