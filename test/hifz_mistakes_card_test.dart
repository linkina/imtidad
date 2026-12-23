import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_mistakes_card.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final lang in ['ar', 'fr', 'en']) {
    testWidgets('carte des erreurs de la veille ($lang)', (t) async {
      var now = DateTime(2026, 12, 12, 21);
      late QuranText text;
      late int baqara;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        final db = await newDatabaseFactoryMemory().openDatabase('m.db');
        await openLocalStores(db);
        hifzStore = await HifzStore.open(db, clock: () => now);
        text = await quranRepository.load(appSettings.riwaya);
        baqara = text.indexOf(2, 282);
        // Le plus long verset du Coran, et trois autres.
        await hifzStore.addError(appSettings.riwaya, text.indexOf(114, 1));
        for (final i in [text.indexOf(112, 1), text.indexOf(103, 1), baqara]) {
          now = now.add(const Duration(minutes: 1));
          await hifzStore.addError(appSettings.riwaya, i);
        }
      });
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      // Le texte se charge hors de l'horloge simulée.
      Future<void> settle() async {
        for (var i = 0; i < 3; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pumpAndSettle();
        }
      }

      Widget app(Key k) => MaterialApp(
        key: k,
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ListView(children: const [HifzMistakesCard()])),
      );
      await t.pumpWidget(app(const ValueKey(1)));
      await settle();
      expect(find.byType(Card), findsNothing); // le jour même

      now = DateTime(2026, 12, 13, 8);
      await t.pumpWidget(app(const ValueKey(2)));
      await settle();
      final l10n = AppLocalizations.of(t.element(find.byType(Card)));
      expect(find.text(l10n.hifzMistakesTitle), findsOneWidget);
      expect(find.text(l10n.hifzMistakesAll(4)), findsOneWidget);

      // Le verset entier s'ouvre sans déborder ; « maîtrisé » le retire.
      final v = text.allVerses[baqara];
      await t.tap(find.text('${v.text}${v.endMarker}'));
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.hifzMistakesDone));
      await settle();
      expect(hifzStore.hasError(appSettings.riwaya, baqara), isFalse);
      expect(find.text(l10n.hifzMistakesAll(4)), findsNothing);
      expect(find.byType(InkWell), findsNWidgets(3));
    });
  }
}
