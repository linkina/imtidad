import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/hifz/hifz_setup_screen.dart' show passageLabel;
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/go_to_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';

void main() {
  final texts = {
    Riwaya.hafs: loadQuran(hafsDocx),
    Riwaya.warsh: loadQuran(warshDocx),
  };

  /// Ouvre la feuille, joue [act] et renvoie ce qui a été choisi.
  Future<Object?> choose(
    WidgetTester t,
    Riwaya riwaya,
    Future<void> Function(AppLocalizations l10n) act, {
    bool passage = true,
    String lang = 'fr',
  }) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final text = texts[riwaya]!;
    final divisions = (await t.runAsync(
      () => QuranDivisions.load(riwaya, text),
    ))!;
    Object? result;
    await t.pumpWidget(
      MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = passage
                  ? await showPassageSheet(
                      context,
                      riwaya: riwaya,
                      text: text,
                      divisions: divisions,
                    )
                  : await showGoToSheet(
                      context,
                      riwaya: riwaya,
                      text: text,
                      divisions: divisions,
                    );
            },
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await act(lookupAppLocalizations(Locale(lang)));
    await t.pumpAndSettle();
    return result;
  }

  Future<void> tab(WidgetTester t, String label) async {
    final f = find.widgetWithText(Tab, label);
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final riwaya in Riwaya.values) {
    final text = texts[riwaya]!;
    testWidgets('passage entier : sourate, juz\', hizb, page ($riwaya)', (
      t,
    ) async {
      final d = (await t.runAsync(() => QuranDivisions.load(riwaya, text)))!;
      expect(
        await choose(t, riwaya, (_) => t.tap(find.byType(ListTile).at(1))),
        (text.indexOf(2, 1), text.indexOf(3, 1) - 1),
      );
      expect(
        await choose(t, riwaya, (l) async {
          await tab(t, l.goToJuz);
          await t.tap(find.text(l.juzLabel(2)));
        }),
        (d.juzStarts[1], d.juzStarts[2] - 1),
      );
      expect(
        await choose(t, riwaya, (l) async {
          await tab(t, l.goToJuz);
          await t.scrollUntilVisible(
            find.text(l.juzLabel(30)),
            400,
            scrollable: find.byType(Scrollable).last,
          );
          await t.tap(find.text(l.juzLabel(30)));
        }),
        (text.indexOf(78, 1), text.allVerses.length - 1),
      );
      expect(
        await choose(t, riwaya, (l) async {
          await tab(t, l.goToHizb);
          await t.tap(find.text(l.hizbLabel(3)));
        }),
        (d.hizbStarts[2], d.hizbStarts[3] - 1),
      );
      final page = await choose(t, riwaya, (l) async {
        await tab(t, l.goToPage);
        await t.enterText(find.byType(TextField), '604');
        await t.tap(find.text(l.ok));
      });
      expect(page, (
        text.firstIndexOnPage(604),
        text.firstIndexOnPage(604) + text.versesOnPage(604).length - 1,
      ));
      expect(
        await choose(t, riwaya, (l) async {
          await tab(t, l.passageVerses);
          await t.tap(find.text(l.ok));
        }),
        (text.indexOf(114, 1), text.allVerses.length - 1),
      );
    });
  }

  for (final lang in ['fr', 'ar', 'en']) {
    testWidgets('Warsh : par thumn ; Hafs : par quart ($lang)', (t) async {
      for (final riwaya in Riwaya.values) {
        final text = texts[riwaya]!;
        final d = (await t.runAsync(() => QuranDivisions.load(riwaya, text)))!;
        final warsh = riwaya == Riwaya.warsh;
        final starts = warsh ? d.eighthStarts! : d.quarterStarts;
        final k = warsh ? 8 : 4;
        Future<void> pick(AppLocalizations l) async {
          expect(
            find.widgetWithText(Tab, warsh ? l.goToQuarter : l.goToThumn),
            findsNothing,
          );
          await tab(t, warsh ? l.goToThumn : l.goToQuarter);
          await t.tap(find.text(l.hizbLabel(2)));
          await t.pumpAndSettle();
          await t.tap(find.text(warsh ? l.thumnLabel(3) : l.quarterLabel(3)));
        }

        expect(await choose(t, riwaya, pick, lang: lang), (
          starts[k + 2],
          starts[k + 3] - 1,
        ));
        // Partie Coran : on va au premier verset.
        expect(
          await choose(t, riwaya, pick, lang: lang, passage: false),
          starts[k + 2],
        );
      }
    });
  }

  test(
    'un passage sur plusieurs sourates nomme la première et la dernière',
    () {
      final text = texts[Riwaya.hafs]!;
      final l10n = lookupAppLocalizations(const Locale('fr'));
      final label = passageLabel(l10n, text, [
        text.indexOf(78, 1),
        text.allVerses.length - 1,
      ]);
      expect(label, contains('v. 1 '));
      expect(label, endsWith('v. 6'));
    },
  );
}
