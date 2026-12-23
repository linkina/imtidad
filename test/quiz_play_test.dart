import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/groups_store.dart';
import 'package:imtidad/src/groups/quiz/quiz_models.dart';
import 'package:imtidad/src/groups/quiz/quiz_screen.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart' show newDatabaseFactoryMemory;

// Fichier à part : le texte du Coran se charge pour de vrai ici, alors que
// l'écran du cercle le laisse en attente dans son propre test.
void main() {
  // Chargé une fois hors des tests : ce qui est mis en cache dans le temps
  // simulé d'un test ne se termine jamais dans le suivant.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final text = await quranRepository.load(Riwaya.hafs);
    await SuraNames.load();
    await QuranDivisions.load(Riwaya.hafs, text);
  });

  setUp(() async {
    final db = await newDatabaseFactoryMemory().openDatabase('q.db');
    groupsStore = await GroupsStore.open(db);
  });

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('fr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: home),
  );

  Future<(MemoryGroupBackend, Group)> circle(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'Amina',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime.now(),
    );
    return (b, g);
  }

  Future<void> waitFor(WidgetTester t, Finder f) async {
    for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump();
    }
    expect(f, findsOneWidget);
  }

  var opened = 0;
  Future<void> open(
    WidgetTester t,
    MemoryGroupBackend b,
    Group g, {
    bool replay = false,
  }) => t.pumpWidget(
    app(
      QuizPlayScreen(
        key: ValueKey(opened++),
        backend: b,
        group: g,
        period: 'p1',
        replay: replay,
      ),
    ),
  );

  /// Répond toujours par la première réponse proposée.
  Future<void> play(WidgetTester t, int from) async {
    for (var i = from; i < questionsPerQuiz; i++) {
      await t.tap(find.byType(InkWell).first);
      await t.pump();
      await t.tap(
        find.text(
          i == questionsPerQuiz - 1 ? 'Voir ma note' : 'Question suivante',
        ),
      );
      await t.pump();
    }
    await t.pump();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('quiz : une partie complète, puis déjà joué', (t) async {
    final (b, g) = await circle(t);
    await open(t, b, g);
    await waitFor(t, find.text('Question 1 / 10'));
    await play(t, 0);
    final score = b.quizOf[g.id]!['p1_a']!;
    expect(score.done, isTrue);
    expect(score.score, inInclusiveRange(0, maxQuizScore));
    expect(find.textContaining('Ta note'), findsOneWidget);

    await open(t, b, g);
    await waitFor(t, find.text('Tu as déjà joué à ce quiz.'));
    await close(t);
  });

  testWidgets('quiz quitté : reprend à la question suivante', (t) async {
    final (b, g) = await circle(t);
    await open(t, b, g);
    await waitFor(t, find.text('Question 1 / 10'));
    await t.tap(find.byType(InkWell).first);
    await t.pump();
    // Quitté après la réponse : la question 1 ne revient pas.
    await close(t);
    expect(b.quizOf[g.id]!['p1_a']!.done, isFalse);
    const key = 'a/';
    final saved = groupsStore.quizProgress('$key${g.id}/p1')!;
    expect(saved.index, 1);

    await open(t, b, g);
    await waitFor(t, find.text('Question 2 / 10'));
    expect(find.text('${saved.score} points'), findsOneWidget);
    // Quitté pendant la question 2 : elle revient avec le temps restant.
    await close(t);
    final again = groupsStore.quizProgress('$key${g.id}/p1')!;
    expect(again.index, 1);
    expect(again.left, lessThan(const Duration(seconds: 20)));

    await open(t, b, g);
    await waitFor(t, find.text('Question 2 / 10'));
    await play(t, 1);
    expect(b.quizOf[g.id]!['p1_a']!.done, isTrue);
    await close(t);
  });

  testWidgets('quiz quitté après la dernière réponse : la note est '
      'enregistrée à la reprise', (t) async {
    final (b, g) = await circle(t);
    await b.startQuiz(
      g,
      const QuizScore(
        uid: 'a',
        name: 'Amina',
        period: 'p1',
        week: 'w',
        month: 'm',
      ),
    );
    await t.runAsync(
      () => groupsStore.setQuizProgress('a/${g.id}/p1', (
        index: questionsPerQuiz,
        score: 80,
        correct: 7,
        left: const Duration(seconds: 20),
      )),
    );
    await open(t, b, g);
    await waitFor(t, find.text('Ta note : 80 / 150'));
    expect(b.quizOf[g.id]!['p1_a']!.score, 80);
    expect(b.quizOf[g.id]!['p1_a']!.done, isTrue);
    await close(t);
  });

  testWidgets('quiz rejoué : seule une meilleure note compte', (t) async {
    final (b, g) = await circle(t);
    Future<void> scored(int score) async {
      b.quizOf[g.id] = {
        'p1_a': QuizScore(
          uid: 'a',
          name: 'Amina',
          period: 'p1',
          week: 'w',
          month: 'm',
          score: score,
          done: true,
        ),
      };
    }

    await scored(maxQuizScore);
    await open(t, b, g, replay: true);
    await waitFor(t, find.text('Question 1 / 10'));
    await play(t, 0);
    await waitFor(t, find.text('Ta meilleure note reste 150 points.'));
    expect(b.quizOf[g.id]!['p1_a']!.score, maxQuizScore);

    // Note de départ sous zéro : toute partie est meilleure.
    await scored(-1);
    await open(t, b, g, replay: true);
    await waitFor(t, find.text('Question 1 / 10'));
    await play(t, 0);
    await waitFor(t, find.text("Bravo, c'est ta nouvelle meilleure note !"));
    expect(b.quizOf[g.id]!['p1_a']!.score, greaterThanOrEqualTo(0));
    await close(t);
  });

  testWidgets('carte : Jouer, Continuer, puis Rejouer', (t) async {
    final (b, g) = await circle(t);
    Future<void> card() async {
      await t.pumpWidget(app(QuizCard(backend: b, group: g)));
      await t.pump();
    }

    await card();
    expect(find.text('Jouer'), findsOneWidget);
    final period = periodKey(QuizRhythm.weekly, DateTime.now());
    await b.startQuiz(
      g,
      QuizScore(uid: 'a', name: 'A', period: period, week: 'w', month: 'm'),
    );
    await card();
    expect(find.text('Continuer'), findsOneWidget);
    expect(find.text('Jouer'), findsNothing);
    await b.finishQuiz(g, period, 40, 4);
    await card();
    expect(find.text('Rejouer'), findsOneWidget);
    expect(find.text('Ta note : 40 / 150'), findsOneWidget);
    await close(t);
  });
}
