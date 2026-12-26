import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/hifz/hifz_tab.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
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
}
