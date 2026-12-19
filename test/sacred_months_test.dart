import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/events/sacred_months.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';
import 'white_days_test.dart' show findDay;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['SACRED_SHOT'] == null) return;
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

  test('Rajab : un seul mois, du 1er au dernier jour', () {
    final day = findDay(DateTime(2026, 12, 1), 7, 9);
    final months = sacredPeriodMonths(day, 0);
    expect(months, hasLength(1));
    final m = months.single;
    expect(m.month, 7);
    expect(hijriOf(m.start, 0).hDay, 1);
    expect(hijriOf(m.end, 0).hMonth, 7);
    expect(hijriOf(m.end.add(const Duration(days: 1)), 0).hDay, 1);
  });

  test('Dhou al-Hijja : Dhou al-Qi\'da, Dhou al-Hijja et Mouharram', () {
    final day = findDay(DateTime(2027, 4, 1), 12, 20);
    final months = sacredPeriodMonths(day, 0);
    expect(months.map((m) => m.month), [11, 12, 1]);
    for (var i = 1; i < 3; i++) {
      expect(
        months[i].start,
        DateTime(
          months[i - 1].end.year,
          months[i - 1].end.month,
          months[i - 1].end.day + 1,
        ),
      );
    }
    expect(months.last.year, months.first.year + 1);
  });

  test('hors des mois sacrés : rien', () {
    final day = findDay(DateTime(2027, 1, 1), 8, 5);
    expect(sacredPeriodMonths(day, 0), isEmpty);
  });

  for (final lang in ['ar', 'fr']) {
    testWidgets('l\'annonce des mois sacrés ($lang)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final quran = loadQuran(hafsDocx);
      final today = findDay(DateTime(2026, 12, 1), 7, 9);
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
                child: SacredMonthsDialog(
                  today: today,
                  quran: Future.value(quran),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('9 · 36'), findsNothing);
      expect(find.textContaining('36'), findsWidgets);
      final out = Platform.environment['SACRED_SHOT'];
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
