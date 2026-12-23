import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/last_recitation.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/hifz/mistake_sheet.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:intl/intl.dart' show DateFormat;

void main() {
  test('groupe autour d\'un verset : jamais hors de sa sourate', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final text = await QuranRepository().load(Riwaya.hafs);
    List<int> verses(int sura, int verse, MistakeRange range) => [
      for (final i in mistakeRange(text, text.indexOf(sura, verse), range))
        text.allVerses[i].number,
    ];
    expect(verses(1, 1, MistakeRange.around), [1, 2, 3]);
    expect(verses(112, 4, MistakeRange.around), [2, 3, 4]);
    expect(verses(114, 6, MistakeRange.around), [4, 5, 6]);
    expect(verses(2, 100, MistakeRange.around), [98, 99, 100, 101, 102]);
    // Les sourates 112 à 114 partagent la dernière page.
    expect(verses(113, 2, MistakeRange.page), [1, 2, 3, 4, 5]);
  });

  testWidgets('dates en arabe : chiffres 0-9, calendrier compris', (t) async {
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    late MaterialLocalizations m;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            m = MaterialLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    final d = DateTime(2026, 12, 23, 17, 45);
    final out = [
      m.formatFullDate(d),
      m.formatMonthYear(d),
      m.formatYear(d),
      m.formatDecimal(23),
      m.formatTimeOfDay(const TimeOfDay(hour: 17, minute: 45)),
      m.formatTimeOfDay(
        const TimeOfDay(hour: 17, minute: 45),
        alwaysUse24HourFormat: true,
      ),
    ].join(' ');
    expect(out, isNot(matches(RegExp('[\u0660-\u0669\u06F0-\u06F9]'))));
  });

  for (final lang in ['ar', 'fr', 'en']) {
    testWidgets('carte de la dernière récitation ($lang)', (t) async {
      var now = DateTime(2026, 12, 12, 21);
      late QuranText text;
      late int a;
      const r = Riwaya.hafs;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        await appSettings.setRiwaya(r);
        final db = await newDatabaseFactoryMemory().openDatabase('m$lang.db');
        await openLocalStores(db);
        hifzStore = await HifzStore.open(db, clock: () => now);
        text = await quranRepository.load(r);
        a = text.indexOf(9, 1);
        // Une erreur plus ancienne, hors de la récitation.
        await hifzStore.addError(r, text.indexOf(112, 1));
        now = DateTime(2026, 12, 13, 21);
        await hifzStore.recordMissed(r, [a, a + 1, a + 2], {a + 1});
        await hifzStore.saveRecitation(
          HifzRecitation(
            id: 'x',
            riwaya: r,
            at: now,
            first: a,
            last: a + 2,
            next: a + 3,
            words: 40,
            wrong: {text.allVerses[a].text.split(' ').length},
          ),
        );
      });
      now = DateTime(2026, 12, 14, 8);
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

      await t.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(children: const [LastRecitationCard()]),
          ),
        ),
      );
      await settle();
      final l10n = AppLocalizations.of(t.element(find.byType(Card)));
      expect(find.textContaining(l10n.lastRecYesterday('')), findsOneWidget);
      expect(find.text(l10n.hifzErrorsCount(1)), findsOneWidget);
      expect(find.text(l10n.lastRecView), findsNothing); // repliée

      await t.tap(find.byIcon(Icons.expand_more));
      await t.pumpAndSettle();
      expect(find.text(l10n.lastRecContinue(4)), findsOneWidget);
      expect(find.text(l10n.lastRecOthers(1)), findsOneWidget);
      await t.tap(find.text(l10n.lastRecView));
      await t.pumpAndSettle();

      // Un seul mot en rouge ; corrigé, il redevient vert.
      final red = Theme.of(t.element(find.byType(LastRecitationScreen)))
          .colorScheme
          .error;
      List<String> reds() => [
        for (final w in t.widgetList<Text>(find.byType(Text)))
          if (w.textSpan case TextSpan(:final children?))
            for (final s in children)
              if (s is TextSpan && s.style?.color == red) s.text!,
      ];
      expect(reds(), ['${text.allVerses[a + 1].text.split(' ').first} ']);
      showMistakeSheet(
        t.element(find.byType(LastRecitationScreen)),
        r,
        text,
        a + 1,
      );
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.hifzMistakesDone));
      await settle();
      expect(reds(), isEmpty);
    });
  }
}
