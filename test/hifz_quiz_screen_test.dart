import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_quiz.dart';
import 'package:imtidad/src/hifz/hifz_quiz_screen.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart' show newDatabaseFactoryMemory;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final lang in ['ar', 'fr', 'en']) {
    testWidgets('quiz fini : on peut en générer un nouveau ($lang)', (t) async {
      t.view.physicalSize = const Size(1080, 6000);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      const r = Riwaya.hafs;
      late QuranText text;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        final db = await newDatabaseFactoryMemory().openDatabase('q$lang.db');
        hifzStore = await HifzStore.open(db);
        text = await quranRepository.load(r);
        await hifzStore.completeSetup(r, text, [
          for (var i = text.indexOf(78, 1); i < text.allVerses.length; i++) i,
        ]);
      });
      final l10n = lookupAppLocalizations(Locale(lang));
      await t.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HifzQuizScreen(riwaya: r, text: text),
        ),
      );
      // La base locale a besoin de vrai temps pour écrire.
      Future<void> tapAndSettle(Finder f) async {
        await t.tap(f);
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pumpAndSettle();
      }

      for (var n = 1; n <= quizLength; n++) {
        expect(find.text(l10n.hifzQuizProgress(n, quizLength)), findsOneWidget);
        await tapAndSettle(find.byType(InkWell).first);
        await tapAndSettle(find.byType(FilledButton));
      }
      expect(hifzStore.quizDoneToday(r), isTrue);
      expect(hifzStore.quizAskedToday(r), hasLength(quizLength));

      await tapAndSettle(find.text(l10n.hifzQuizNew));
      expect(find.text(l10n.hifzQuizProgress(1, quizLength)), findsOneWidget);
      await tapAndSettle(find.byType(InkWell).first);
      expect(hifzStore.quizAskedToday(r), hasLength(quizLength + 1));
      expect(t.takeException(), isNull);
    });
  }
}
