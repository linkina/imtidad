import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/events/event_announce.dart';
import 'package:imtidad/src/events/event_dialog.dart';
import 'package:imtidad/src/events/event_texts.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';

/// Lettres de base seulement, pour comparer sans les signes.
String bare(String s) => s
    .replaceAll('\u0671', '\u0627')
    .replaceAll(RegExp(r'[^\u0621-\u063A\u0641-\u064A ]'), '');

String verseText(String docx, EventVerse v) {
  final q = loadQuran(docx);
  return [
    for (final x in q.suras[v.sura - 1].verses)
      if (x.number >= v.from && x.number <= v.to) x.text,
  ].map(bare).join(' ');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['FLYER_SHOT'] == null) return;
    // Pour la capture seulement : vraies polices au lieu des carrés de test.
    for (final (family, file) in [
      ('KFGQPC Hafs', 'assets/fonts/kfgqpc-hafs-3.0.ttf'),
      ('Roboto', 'assets/fonts/amiri-regular.ttf'),
    ]) {
      final bytes = File(file).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  test('le verset de Ramadan parle du jeûne dans les deux riwayat', () {
    expect(
      verseText(hafsDocx, eventVerse(AppEvent.ramadan, Riwaya.hafs)!),
      contains('صيام'),
    );
    expect(
      verseText(warshDocx, eventVerse(AppEvent.ramadan, Riwaya.warsh)!),
      contains('صيام'),
    );
  });

  test('les versets des dix nuits et de Dhul-Hijja se chargent', () {
    for (final docx in [hafsDocx, warshDocx]) {
      expect(
        verseText(docx, eventVerse(AppEvent.lastTen, Riwaya.hafs)!),
        contains('شهر'),
      );
      expect(
        verseText(docx, eventVerse(AppEvent.dhulHijja, Riwaya.hafs)!),
        contains('فجر'),
      );
    }
    // At-Tawba 36, même numéro dans les deux riwayat.
    for (final (docx, r) in [
      (hafsDocx, Riwaya.hafs),
      (warshDocx, Riwaya.warsh),
    ]) {
      expect(
        verseText(docx, eventVerse(AppEvent.sacredMonths, r)!),
        allOf(contains('شهور'), contains('حرم')),
      );
    }
    // Arafa, Achoura et Shawwal ont un hadith à la place.
    for (final e in [AppEvent.arafa, AppEvent.ashura, AppEvent.shawwal]) {
      expect(eventHadith(e), isNotNull);
    }
    expect(eventHadith(AppEvent.ramadan), isNull);
    expect(eventVerse(AppEvent.arafa, Riwaya.hafs), isNull);
    expect(eventVerse(AppEvent.ashura, Riwaya.hafs), isNull);
    expect(eventVerse(AppEvent.shawwal, Riwaya.hafs), isNull);
  });

  testWidgets('le flyer montre le verset et sa référence', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final quran = loadQuran(hafsDocx);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Center(
              child: EventDialog(
                event: AppEvent.ramadan,
                quran: Future.value(quran),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => bare(t.data ?? t.textSpan?.toPlainText() ?? ''));
    expect(shown.where((t) => t.contains('صيام')), hasLength(1));
    expect(
      find.text('${suraName(2).replaceAll('\u200E', '')} · الآية 183'),
      findsOneWidget,
    );
    final out = Platform.environment['FLYER_SHOT'];
    if (out != null) {
      await tester.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File(out).writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
  });

  testWidgets('le flyer de Shawwal montre le hadith et sa source', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Center(child: EventDialog(event: AppEvent.shawwal)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(eventHadith(AppEvent.shawwal)!), findsOneWidget);
    expect(find.text('Rapporté par Muslim'), findsOneWidget);
  });
}
