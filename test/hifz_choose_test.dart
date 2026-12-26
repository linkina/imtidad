import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/hifz/hifz_tab.dart';
import 'package:imtidad/src/hifz/known_picker.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

void main() {
  const r = Riwaya.hafs;
  final text = loadQuran(hafsDocx);

  for (final lang in ['fr', 'ar', 'en']) {
    testWidgets('tasmi3 : le choix libre reste visible et ouvrable, même avec '
        'une reprise et quatre révisions ($lang)', (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        var now = DateTime(2026, 12, 12, 9);
        final db = await newDatabaseFactoryMemory().openDatabase('c$lang.db');
        hifzStore = await HifzStore.open(db, clock: () => now);
        await hifzStore.completeSetup(r, text, const []);
        await hifzStore.setRhythm(reviewPages: 5);
        await hifzStore.addKnown(r, text, {
          for (var i = text.indexOf(78, 1); i < text.allVerses.length; i++) i,
        });
        now = DateTime(2026, 12, 13, 9);
        final a = text.indexOf(2, 1);
        await hifzStore.saveRecitation(
          HifzRecitation(
            id: 'x',
            riwaya: r,
            at: now,
            first: a,
            last: a + 9,
            next: a + 5,
            words: 10,
            wrong: const {},
          ),
        );
        await QuranDivisions.load(r, text);
      });
      final l10n = lookupAppLocalizations(Locale(lang));
      await t.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: HifzModes(riwaya: r, text: text),
          ),
        ),
      );
      await t.tap(find.text(l10n.hifzTasmi3Tile));
      await t.pumpAndSettle();
      expect(find.text(l10n.hifzContinue), findsOneWidget);
      expect(find.text(l10n.hifzTodayReview), findsNWidgets(4));
      expect(t.takeException(), isNull);
      final free = find.byIcon(Icons.edit_note);
      expect(free.hitTestable(), findsOneWidget);
      await t.tap(free);
      // Les divisions se chargent hors de l'horloge simulée.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
      expect(find.widgetWithText(Tab, l10n.passageVerses), findsOneWidget);
    });
  }

  testWidgets('Apprendre et la saisie manuelle : la sourate et ses versets au '
      'même endroit', (t) async {
    t.view.physicalSize = const Size(400, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await appSettings.setRiwaya(r);
      final db = await newDatabaseFactoryMemory().openDatabase('manuel.db');
      await openLocalStores(db);
      hifzStore = await HifzStore.open(db);
      await hifzStore.completeSetup(r, text, const []);
      await quranRepository.load(r);
      await QuranDivisions.load(r, text);
    });
    final l10n = lookupAppLocalizations(const Locale('fr'));
    // Les fichiers se chargent hors de l'horloge simulée.
    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await t.pumpAndSettle();
      }
    }

    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: HifzTab()),
      ),
    );
    await settle();

    Future<void> openFatiha(String action) async {
      final sura = find.text(text.suras[0].headers.first).hitTestable();
      expect(sura, findsOneWidget);
      await t.tap(sura);
      await t.pumpAndSettle();
      expect(find.text(l10n.passageFrom), findsOneWidget);
      expect(find.text(l10n.passageTo), findsOneWidget);
      expect(find.text(action), findsOneWidget);
    }

    await t.tap(
      find.descendant(
        of: find.byType(HifzModes),
        matching: find.text(l10n.hifzLearn),
      ),
    );
    await settle();
    await t.tap(find.byIcon(Icons.edit_note));
    await settle();
    await openFatiha(l10n.startLabel);
    // On referme les deux fenêtres.
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await t.pumpAndSettle();
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await t.pumpAndSettle();

    await t.tap(find.text(l10n.hifzManualLearned));
    await settle();
    // Pas d'onglets : un appui sur un juz' le noterait en entier.
    expect(find.byType(Tab), findsNothing);
    await openFatiha(l10n.ok);
    await t.tap(find.byType(DropdownButton<int>).first);
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.verseNumber(5)).last);
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.ok));
    await settle();
    expect(hifzStore.cards(r).keys.toSet(), {4, 5, 6});
  });

  testWidgets(
    'Ce que je connais déjà : versets d\'une sourate, sur une ligne',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() => QuranDivisions.load(r, text));
      var selected = <int>{};
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: KnownPicker(
              riwaya: r,
              text: text,
              selected: selected,
              onChanged: (s) => selected = s,
            ),
          ),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('fr'));
      await t.tap(find.text(l10n.juzLabel(30)));
      await t.pumpAndSettle();
      // La dernière sourate est la première de la liste.
      await t.tap(find.text(l10n.knownVerses).first);
      await t.pumpAndSettle();
      expect(find.byType(DropdownButton<int>), findsNWidgets(2));
      await t.tap(find.byType(DropdownButton<int>).first);
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.verseNumber(4)).last);
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.ok));
      await t.pumpAndSettle();
      final first = text.indexOf(114, 1);
      expect(selected, {first + 3, first + 4, first + 5});
    },
  );
}
