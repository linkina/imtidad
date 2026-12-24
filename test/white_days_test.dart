import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/siyam/white_days.dart';
import 'package:material_ui/material_ui.dart';

import 'event_texts_test.dart' show bare, verseText;
import 'quran/test_support.dart';

HijriCalendar hijri(int year, int month, int day) => HijriCalendar()
  ..hYear = year
  ..hMonth = month
  ..hDay = day;

/// Premier jour grégorien, à partir de [from], qui tombe le [hDay] du mois
/// hégirien [hMonth] (calendrier calculé, sans décalage).
DateTime findDay(DateTime from, int hMonth, int hDay) {
  var d = from;
  while (true) {
    final h = hijriOf(d, 0);
    if (h.hMonth == hMonth && h.hDay == hDay) return d;
    d = DateTime(d.year, d.month, d.day + 1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['WHITE_DAYS_SHOT'] == null) return;
    // Pour la capture seulement : vraies polices au lieu des carrés de test.
    for (final (family, file) in [
      ('KFGQPC Hafs', 'assets/fonts/kfgqpc-hafs-3.0.ttf'),
      ('Amiri', 'assets/fonts/amiri-regular.ttf'),
      ('Roboto', 'assets/fonts/amiri-regular.ttf'),
      ('FlutterTest', 'assets/fonts/amiri-regular.ttf'),
      (
        'MaterialIcons',
        '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ),
    ]) {
      if (!File(file).existsSync()) continue;
      final bytes = File(file).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  test('la fenêtre s\'affiche du 12 au 15, sauf Ramadan et Dhou al-Hijja', () {
    expect(whiteDaysPopupDay(hijri(1448, 7, 11)), isNull);
    for (final d in [12, 13, 14, 15]) {
      expect(whiteDaysPopupDay(hijri(1448, 7, d)), d);
    }
    expect(whiteDaysPopupDay(hijri(1448, 7, 16)), isNull);
    expect(whiteDaysPopupDay(hijri(1448, 9, 13)), isNull);
    expect(whiteDaysPopupDay(hijri(1448, 12, 13)), isNull);
    // Le 12 Chaabane annonce les 13-15 Chaabane, avant Ramadan.
    expect(whiteDaysPopupDay(hijri(1448, 8, 12)), 12);
  });

  test('les trois dates suivent le jour hégirien', () {
    final dates = whiteDaysDates(DateTime(2026, 12, 31), 14);
    expect(dates, [
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 1),
    ]);
    expect(
      whiteDaysDates(DateTime(2026, 12, 21), 12).first,
      DateTime(2026, 12, 22),
    );
  });

  test('une seule fois par jour, et pas si elle est désactivée', () {
    final day13 = findDay(DateTime(2026, 12, 1), 7, 13);
    final at = DateTime(day13.year, day13.month, day13.day, 9);
    final key = whiteDaysPopupKey(at, 0, enabled: true, shownDay: null);
    expect(key, SiyamStore.dayKey(day13));
    expect(whiteDaysPopupKey(at, 0, enabled: true, shownDay: key), isNull);
    expect(whiteDaysPopupKey(at, 0, enabled: false, shownDay: null), isNull);
    // Le lendemain, elle revient.
    final next = at.add(const Duration(days: 1));
    expect(whiteDaysPopupKey(next, 0, enabled: true, shownDay: key), isNotNull);
    // Avant 4 h, c'est encore la veille (comme pour les adhkar).
    final day11 = findDay(DateTime(2026, 12, 1), 7, 11);
    final night = DateTime(day11.year, day11.month, day11.day + 1, 2);
    expect(whiteDaysPopupKey(night, 0, enabled: true, shownDay: null), isNull);
  });

  test('le verset Adh-Dhariyat 55 est le même dans les deux riwayat', () {
    for (final docx in [hafsDocx, warshDocx]) {
      expect(
        verseText(docx, whiteDaysVerse),
        allOf(contains('وذكر'), contains('ذكرى'), contains('تنفع')),
      );
    }
  });

  for (final lang in ['ar', 'fr']) {
    testWidgets('la fenêtre du 13 ($lang) montre les dates et le hadith', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2600);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final quran = loadQuran(hafsDocx);
      final today = DateTime(2026, 12, 22);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          theme: ThemeData(fontFamily: 'Amiri'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            backgroundColor: Colors.black54,
            body: RepaintBoundary(
              key: key,
              child: Center(
                child: WhiteDaysDialog(
                  today: today,
                  hijri: hijri(1448, 7, 13),
                  fasted: const [false, false, false],
                  quran: Future.value(quran),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(whiteDaysHadith), findsOneWidget);
      final shown = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => bare(t.data ?? t.textSpan?.toPlainText() ?? ''));
      expect(shown.where((t) => t.contains('الذكرى')), hasLength(1));
      expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
      final out = Platform.environment['WHITE_DAYS_SHOT'];
      if (out != null) {
        await tester.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 2.75);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File(out.replaceAll('.png', '-$lang.png'))
              .writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
    });
  }
}
