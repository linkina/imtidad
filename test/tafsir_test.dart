import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/hijri_date.dart' show latinDigits;
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/tafsir/tafsir_repository.dart';
import 'package:imtidad/src/tafsir/tafsir_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

final _marks = RegExp('[\u064b-\u065f\u0670\u0640]');

void main() {
  final hafs = loadQuran(hafsDocx);
  final warsh = loadQuran(warshDocx);
  final nuzul = parseNuzul(
    File('assets/tafsir/asbab_ar.json').readAsStringSync(),
  );
  final all = [for (final s in nuzul.suras) ...nuzul.ofSura(s)];

  for (final e in TafsirEdition.values) {
    test('${e.name} : un texte pour chacun des 6236 versets', () {
      final data = parseTafsir(File(e.asset).readAsStringSync());
      expect(data.length, 114);
      for (final s in hafs.suras) {
        expect(data[s.number - 1].length, s.verses.length, reason: '$s');
      }
      expect(data.expand((s) => s).every((t) => t.trim().isNotEmpty), isTrue);
    });
  }

  test('Warsh : chaque verset trouve son tafsir, aucun texte oublié', () {
    for (final s in warsh.suras) {
      final count = hafs.suras[s.number - 1].verses.length;
      final seen = <int>{};
      var previous = 1;
      for (final v in s.verses) {
        final found = hafsVerses(Riwaya.warsh, s.number, v.number);
        expect(found, isNotEmpty);
        expect(found.first, greaterThanOrEqualTo(previous));
        expect(found.last, lessThanOrEqualTo(count));
        previous = found.last;
        seen.addAll(found);
      }
      expect(seen.length, count, reason: 'sourate ${s.number}');
    }
  });

  test('récits : numéros de versets valides et note toujours présente', () {
    expect(all.length, 108);
    for (final n in all) {
      expect(n.first, lessThanOrEqualTo(n.last));
      expect(n.last, lessThanOrEqualTo(hafs.suras[n.sura - 1].verses.length));
      expect(n.text.trim(), isNotEmpty);
      expect(n.text.contains(RegExp('[¬¥]')), isFalse);
      final notes = n.grading.join(' ').replaceAll(_marks, '');
      final sahihayn = RegExp('لبخاري|مسلم').hasMatch(notes);
      expect(
        sahihayn || RegExp('صحيح|صحح|حسن').hasMatch(notes),
        isTrue,
        reason: '${n.sura}:${n.first}',
      );
      // Aucun mot de faiblesse dans les notes.
      expect(
        RegExp('ضعيف|ضعف|مجهول|مبهم|منقطع|متروك|لشواهده|لغيره').hasMatch(notes),
        isFalse,
        reason: '${n.sura}:${n.first} $notes',
      );
    }
  });

  test('récits : le verset Warsh correspond au même passage', () {
    // Compte Hafs 2:125 = compte Warsh 2:124.
    expect(nuzul.ofVerse(Riwaya.hafs, 2, 125), isNotEmpty);
    expect(riwayaVerses(Riwaya.warsh, 2, 125, 125), (124, 124));
    expect(
      nuzul.ofVerse(Riwaya.warsh, 2, 124),
      nuzul.ofVerse(Riwaya.hafs, 2, 125),
    );
    expect(nuzul.ofVerse(Riwaya.hafs, 1, 1), isEmpty);
  });

  group('écrans', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
    });

    Future<void> pump(WidgetTester tester, Widget view, String lang) async {
      await tester.runAsync(() async {
        await tafsirRepository.loadNuzul();
        for (final e in TafsirEdition.values) {
          await tafsirRepository.load(e);
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: view),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Laisse arriver le texte du tafsir, lu hors du temps simulé.
    Future<void> settle(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    QuranText text(Riwaya r) => r == Riwaya.hafs ? hafs : warsh;

    testWidgets('tafsir en français, puis en arabe', (tester) async {
      final index = hafs.indexOf(108, 1);
      await pump(
        tester,
        TafsirView(riwaya: Riwaya.hafs, text: text(Riwaya.hafs), index: index),
        'fr',
      );
      await settle(tester);
      final fr = parseTafsir(
        File(TafsirEdition.mukhtasarFr.asset).readAsStringSync(),
      );
      expect(find.text(fr[107][0]), findsOneWidget);
      await tester.tap(find.text('التفسير الميسر'));
      await settle(tester);
      final ar = parseTafsir(
        File(TafsirEdition.muyassarAr.asset).readAsStringSync(),
      );
      expect(find.text(ar[107][0]), findsOneWidget);
      expect(appSettings.tafsirEdition, TafsirEdition.muyassarAr);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await settle(tester);
      expect(find.text(ar[107][1]), findsOneWidget);
    });

    testWidgets('références en chiffres 0-9, fichier intact', (tester) async {
      final data = parseTafsir(
        File(TafsirEdition.mukhtasarAr.asset).readAsStringSync(),
      );
      final digits = RegExp('[\u0660-\u0669]');
      final sura = data.indexWhere((s) => s.any(digits.hasMatch));
      final verse = data[sura].indexWhere(digits.hasMatch);
      final source = data[sura][verse];
      await pump(
        tester,
        TafsirView(
          riwaya: Riwaya.hafs,
          text: hafs,
          index: hafs.indexOf(sura + 1, verse + 1),
        ),
        'ar',
      );
      await settle(tester);
      expect(find.text(source), findsNothing);
      expect(find.text(latinDigits(source)), findsOneWidget);
    });

    testWidgets('Warsh : note sur la lecture de Hafs', (tester) async {
      await pump(
        tester,
        TafsirView(
          riwaya: Riwaya.warsh,
          text: text(Riwaya.warsh),
          index: warsh.indexOf(108, 1),
        ),
        'fr',
      );
      expect(find.textContaining('lecture de Hafs'), findsOneWidget);
    });

    testWidgets('récits d\'une sourate, avec leur note', (tester) async {
      await pump(tester, const NuzulView(riwaya: Riwaya.hafs, sura: 111), 'fr');
      final n = nuzul.ofSura(111).single;
      expect(find.text(n.text), findsOneWidget);
      expect(find.text('Versets 1 à 5'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text(n.grading.single), findsOneWidget);
    });
  });
}
