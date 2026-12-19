import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/events/ramadan_flyer.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';
import 'white_days_test.dart' show findDay;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['RAMADAN_SHOT'] == null) return;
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

  test('dates de Ramadan : 1er jour, veille du 21, dernier jour', () {
    final day = findDay(DateTime(2027, 1, 15), 9, 3);
    final d = ramadanDates(day, 0);
    expect(hijriOf(d.start, 0).hDay, 1);
    expect(hijriOf(d.lastTen, 0).hDay, 21);
    final next = d.end.add(const Duration(days: 1));
    expect(hijriOf(d.end, 0).hMonth, 9);
    expect(hijriOf(next, 0).hMonth, 10);
  });

  for (final lang in ['ar', 'fr']) {
    testWidgets('l\'annonce de Ramadan ($lang)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final quran = loadQuran(hafsDocx);
      final today = findDay(DateTime(2027, 1, 15), 9, 1);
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
                child: RamadanDialog(today: today, quran: Future.value(quran)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('183'), findsOneWidget);
      final out = Platform.environment['RAMADAN_SHOT'];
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
