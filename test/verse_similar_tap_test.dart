import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/similar_verses.dart';
import 'package:imtidad/src/reader/mushaf_reader_screen.dart';
import 'package:imtidad/src/reader/similar_verses_view.dart';
import 'package:imtidad/src/reader/verse_reader_screen.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:imtidad/src/tafsir/tafsir_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

void main() {
  final texts = {
    Riwaya.hafs: loadQuran(hafsDocx),
    Riwaya.warsh: loadQuran(warshDocx),
  };

  // Chargés une fois, hors du temps simulé : les écrans gardent en mémoire
  // ces chargements d'un test à l'autre.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadNuzulQuietly();
    for (final riwaya in Riwaya.values) {
      final text = await quranRepository.load(riwaya);
      await QuranDivisions.load(riwaya, text);
    }
  });

  /// Laisse finir les chargements et les animations.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> check(
    WidgetTester t,
    Riwaya riwaya, {
    ChallengeId? challenge,
  }) async {
    // Grand écran : le verset et la fenêtre tiennent en entier.
    t.view.physicalSize = const Size(1000, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final text = texts[riwaya]!;
    final sura = challenge?.sura ?? 2;
    final first = text.indexOf(sura, 1);
    final last = first + text.suras[sura - 1].verses.length;
    final index = [
      for (var i = first; i < last; i++)
        if (hasSimilarVerses(riwaya, i)) i,
    ].first;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('verse_similar.db'),
      );
    });
    final position = wirdStore.position(riwaya);
    final v = text.allVerses[index];
    final verse = find.text('${v.text}${v.endMarker}');

    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: VerseReaderScreen(
          riwaya: riwaya,
          challenge: challenge,
          initialIndex: index,
        ),
      ),
    );
    await settle(t);
    expect(verse, findsOneWidget);

    await t.tap(verse);
    await settle(t);
    expect(find.byType(SimilarVersesList), findsOneWidget);

    // Le bouton sous le verset ouvre la même fenêtre.
    Navigator.of(t.element(find.byType(SimilarVersesList))).pop();
    await settle(t);
    expect(find.byType(SimilarVersesList), findsNothing);
    await t.tap(find.byIcon(Icons.compare_arrows));
    await settle(t);
    expect(find.byType(SimilarVersesList), findsOneWidget);

    // Ouvrir un passage similaire, puis revenir au verset de départ.
    await t.tap(
      find
          .descendant(
            of: find.byType(SimilarVersesList),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await settle(t);
    expect(find.byType(MushafReaderScreen), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await settle(t);
    expect(find.byType(MushafReaderScreen), findsNothing);
    expect(verse, findsOneWidget);
    expect(wirdStore.position(riwaya), position);
    expect(wirdStore.todayAmount, 0);

    // Glisser sur le verset change toujours de verset, sans rien ouvrir.
    await t.fling(verse, const Offset(400, 0), 1500);
    await settle(t);
    expect(verse, findsNothing);
    expect(find.byType(SimilarVersesList), findsNothing);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  }

  for (final riwaya in Riwaya.values) {
    testWidgets(
      'wird, ${riwaya.name} : toucher un verset bleu ouvre les similaires',
      (t) => check(t, riwaya),
    );
    testWidgets(
      'défi, ${riwaya.name} : toucher un verset bleu ouvre les similaires',
      (t) => check(t, riwaya, challenge: ChallengeId.kahf),
    );
  }
}
