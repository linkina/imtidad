import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/similar_verses.dart';
import 'package:imtidad/src/reader/similar_verses_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

String _passage(QuranText t, VerseRange r) =>
    t.allVerses.sublist(r.first, r.last + 1).map((v) => v.text).join(' ');

void main() {
  final hafs = loadQuran(hafsDocx);
  final warsh = loadQuran(warshDocx);

  Set<(int, int)> refs(QuranText t, Riwaya r, int sura, int verse) => {
    for (final l in similarVerses(r, t.indexOf(sura, verse)))
      (t.allVerses[l.other.first].sura, t.allVerses[l.other.first].number),
  };

  test('Hafs : liens connus de la source, dans les deux sens', () {
    expect(refs(hafs, Riwaya.hafs, 2, 5), contains((31, 5)));
    expect(refs(hafs, Riwaya.hafs, 31, 5), contains((2, 5)));
    expect(refs(hafs, Riwaya.hafs, 2, 35), contains((7, 19)));
    // Verset sans verset similaire dans la source.
    expect(hasSimilarVerses(Riwaya.hafs, hafs.indexOf(2, 282)), isFalse);
  });

  test('Warsh : numéros reportés (2:5 Hafs = 2:4 Warsh)', () {
    expect(refs(warsh, Riwaya.warsh, 2, 4), contains((31, 4)));
    expect(refs(warsh, Riwaya.warsh, 31, 4), contains((2, 4)));
  });

  for (final (riwaya, text) in [(Riwaya.hafs, hafs), (Riwaya.warsh, warsh)]) {
    test('${riwaya.name} : chaque lien est valable et partage des mots', () {
      var links = 0, shared = 0;
      for (var i = 0; i < text.allVerses.length; i++) {
        final seen = <VerseRange>{};
        for (final l in similarVerses(riwaya, i)) {
          links++;
          expect(l.own.first <= i && i <= l.own.last, isTrue);
          expect(l.other.last, lessThan(text.allVerses.length));
          expect(
            i < l.other.first || i > l.other.last,
            isTrue,
            reason: 'le verset $i est cité comme similaire à lui-même',
          );
          expect(seen.add(l.other), isTrue, reason: 'doublon au verset $i');
          final other = _passage(text, l.other);
          final kinds = compareWords(_passage(text, l.own), other);
          expect(kinds, hasLength(other.split(' ').length));
          if (kinds.contains(WordMatch.same)) shared++;
        }
      }
      printOnFailure('$shared / $links');
      expect(links, greaterThan(2500));
      expect(shared / links, greaterThan(0.98));
    });
  }

  test('comparaison : mot changé, partie hors ressemblance', () {
    const s = WordMatch.same, d = WordMatch.different, o = WordMatch.outside;
    expect(compareWords('ب ج د ه', 'ب ج د ه'), [s, s, s, s]);
    expect(compareWords('ب ج د ه و', 'ب ج ز ه و'), [s, s, d, s, s]);
    // Fin différente : marquée.
    expect(compareWords('ب ج د ه', 'ب ج د ز'), [s, s, s, d]);
    // Les deux continuent autrement : seul le premier mot est marqué.
    expect(compareWords('ب ج د ر', 'ب ج د ز ح ط ي'), [s, s, s, d, o, o, o]);
    // Longue suite sans rapport : estompée.
    expect(compareWords('ب ج د', 'ب ج د ز ح ط ي'), [s, s, s, o, o, o, o]);
  });

  testWidgets('liste : le texte officiel est affiché tel quel', (t) async {
    SharedPreferences.setMockInitialValues({});
    appSettings = await AppSettings.open();
    for (final (riwaya, text, sura, verse) in [
      (Riwaya.hafs, hafs, 2, 49),
      (Riwaya.warsh, warsh, 2, 48),
    ]) {
      final index = text.indexOf(sura, verse);
      int? opened;
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SimilarVersesList(
                key: ValueKey(riwaya),
                riwaya: riwaya,
                text: text,
                index: index,
                onOpen: (i) => opened = i,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final links = similarVerses(riwaya, index);
      expect(links, isNotEmpty);
      for (final l in links) {
        final official = [
          for (final v in text.allVerses.sublist(
            l.other.first,
            l.other.last + 1,
          ))
            '${v.text}${v.endMarker}',
        ].join(' ');
        expect(find.text(official, findRichText: true), findsOneWidget);
      }
      await t.tap(find.byType(InkWell).first);
      expect(opened, links.first.other.first);
    }
  });
}
