import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/groups_store.dart';
import 'package:imtidad/src/groups/quiz/quiz_models.dart';
import 'package:imtidad/src/groups/quiz/quiz_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

// Fichier à part : le texte du Coran se charge pour de vrai ici, alors que
// l'écran du cercle le laisse en attente dans son propre test.
void main() {
  setUp(() async {
    final db = await newDatabaseFactoryMemory().openDatabase('q.db');
    groupsStore = await GroupsStore.open(db);
  });

  testWidgets('quiz : une partie complète, un seul essai', (t) async {
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'Amina',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime.now(),
    );
    Widget app(Widget home) => MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(QuizPlayScreen(backend: b, group: g, period: 'p1')));
    for (
      var i = 0;
      i < 100 && find.text('Question 1 / 10').evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump();
    }
    expect(find.text('Question 1 / 10'), findsOneWidget);
    for (var i = 0; i < questionsPerQuiz; i++) {
      // Toujours la première réponse proposée.
      await t.tap(find.byType(InkWell).first);
      await t.pump();
      await t.tap(
        find.text(
          i == questionsPerQuiz - 1 ? 'Voir ma note' : 'Question suivante',
        ),
      );
      await t.pump();
    }
    final score = b.quizOf[g.id]!['p1_a']!;
    expect(score.done, isTrue);
    expect(score.score, inInclusiveRange(0, maxQuizScore));
    expect(find.textContaining('Ta note'), findsOneWidget);

    // Second essai refusé.
    await t.pumpWidget(
      app(
        QuizPlayScreen(
          key: const ValueKey(2),
          backend: b,
          group: g,
          period: 'p1',
        ),
      ),
    );
    for (
      var i = 0;
      i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump();
    }
    expect(find.text('Tu as déjà joué à ce quiz.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
