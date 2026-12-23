import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/events/eid_flyer.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';
import 'white_days_test.dart' show findDay;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['EID_SHOT'] == null) return;
    // Pour la capture seulement : vraies polices au lieu des carrés de test.
    for (final (family, file) in [
      ('KFGQPC Hafs', 'assets/fonts/kfgqpc-hafs-3.0.ttf'),
      ('KFGQPC Warsh', 'assets/fonts/kfgqpc-warsh-3.0.ttf'),
      ('Amiri', 'assets/fonts/amiri-regular.ttf'),
      ('Roboto', 'assets/fonts/amiri-regular.ttf'),
      ('FlutterTest', 'assets/fonts/amiri-regular.ttf'),
      (
        'MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ),
    ]) {
      if (!File(file).existsSync()) continue;
      final bytes = File(file).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  test('la fête tombe le 1 Chawwal et le 10 Dhou al-Hijja seulement', () {
    final fitr = findDay(DateTime(2027, 1, 15), 10, 1);
    final adha = findDay(DateTime(2027, 1, 15), 12, 10);
    expect(eidOn(fitr, 0), Eid.fitr);
    expect(eidOn(adha, 0), Eid.adha);
    expect(eidOn(fitr.add(const Duration(days: 1)), 0), isNull);
    expect(eidOn(adha.add(const Duration(days: 1)), 0), isNull);
  });

  test('les versets sont des portions exactes du mushaf', () {
    for (final (riwaya, docx) in [
      (Riwaya.hafs, hafsDocx),
      (Riwaya.warsh, warshDocx),
    ]) {
      final quran = loadQuran(docx);
      final ref = eidVerse(Eid.fitr, riwaya);
      final v = quran.suras[ref.sura - 1].verses[ref.from - 1];
      final shown = eidVerseText(Eid.fitr, riwaya, quran);
      expect('${v.text}${v.endMarker}', endsWith(shown));
      expect(shown.split(' ').length, greaterThanOrEqualTo(9));
      expect(
        eidVerseText(Eid.adha, riwaya, quran),
        contains(quran.suras[107].verses[1].text),
      );
    }
  });

  for (final eid in Eid.values) {
    for (final lang in ['ar', 'fr', 'en']) {
      for (final riwaya in [Riwaya.hafs, Riwaya.warsh]) {
        testWidgets('vœux ${eid.name} ($lang, ${riwaya.name})', (tester) async {
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 2.75;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          final quran = loadQuran(
            riwaya == Riwaya.warsh ? warshDocx : hafsDocx,
          );
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: Locale(lang),
              theme: ThemeData(fontFamily: 'Amiri'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                backgroundColor: Colors.black54,
                body: RepaintBoundary(
                  key: key,
                  child: Center(
                    child: EidDialog(
                      eid: eid,
                      today: findDay(DateTime(2027, 1, 15), eid.month, eid.day),
                      riwaya: riwaya,
                      quran: Future.value(quran),
                      onShare: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(eidTakbir), findsOneWidget);
          expect(find.text(eidDua), findsOneWidget);
          final out = Platform.environment['EID_SHOT'];
          if (out != null) {
            await tester.runAsync(() async {
              final b =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final img = await b.toImage(pixelRatio: 2.75);
              final data = await img.toByteData(format: ui.ImageByteFormat.png);
              File('$out/${eid.name}-$lang-${riwaya.name}.png')
                  .writeAsBytesSync(data!.buffer.asUint8List());
            });
          }
        });
      }
    }
  }
}
