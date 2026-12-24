import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/challenges/challenge_control.dart';
import 'package:imtidad/src/challenges/kahf_popup.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'event_texts_test.dart' show bare, verseText;
import 'quran/test_support.dart';

Widget app(String lang, Widget child, {Key? shot}) => MaterialApp(
  locale: Locale(lang),
  theme: ThemeData(fontFamily: 'Amiri'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    backgroundColor: Colors.black54,
    body: RepaintBoundary(
      key: shot,
      child: Center(child: child),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final thursday = DateTime(2026, 12, 24, 20);
  final friday = DateTime(2026, 12, 25, 9);

  setUpAll(() async {
    await SuraNames.load();
    if (Platform.environment['KAHF_SHOT'] == null) return;
    // Pour la capture seulement : vraies polices au lieu des carrés de test.
    for (final (family, file) in [
      ('KFGQPC Hafs', 'assets/fonts/kfgqpc-hafs-3.0.ttf'),
      ('Amiri', 'assets/fonts/amiri-regular.ttf'),
      ('Roboto', 'assets/fonts/amiri-regular.ttf'),
      ('FlutterTest', 'assets/fonts/amiri-regular.ttf'),
      ('MaterialIcons', Platform.environment['ICONS_FONT'] ?? ''),
    ]) {
      if (!File(file).existsSync()) continue;
      final bytes = File(file).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  test('seulement le vendredi, une fois, et pas si elle est désactivée', () {
    String? key(DateTime at, {bool enabled = true, String? shown}) =>
        kahfPopupKey(at, enabled: enabled, shownDay: shown);
    expect(key(thursday), isNull);
    expect(key(friday), '2026-12-25');
    expect(key(friday, enabled: false), isNull);
    expect(key(friday, shown: '2026-12-25'), isNull);
    expect(key(DateTime(2026, 12, 26, 1)), isNull);
    // Elle revient le vendredi suivant.
    expect(key(DateTime(2027, 1, 1, 9), shown: '2026-12-25'), '2027-01-01');
  });

  test('le verset affiché ouvre Al-Kahf dans les deux riwayat', () {
    for (final docx in [hafsDocx, warshDocx]) {
      expect(
        verseText(docx, kahfPopupVerse),
        allOf(contains('أنزل على عبده'), contains('عوجا')),
      );
    }
  });

  group('à l\'ouverture', () {
    late QuranText text;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      challengeControl.apply({'format': 1});
      final db = await newDatabaseFactoryMemory().openDatabase('k.db');
      wirdStore = await WirdStore.open(db);
      text = await quranRepository.load(appSettings.riwaya);
    });

    Future<void> open(WidgetTester tester, {bool onTop = true}) async {
      tester.view.physicalSize = const Size(1080, 2600);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app('fr', const SizedBox()));
      final context = tester.element(find.byType(Scaffold));
      // Temps réel : le mushaf est chargé hors du temps simulé.
      await tester.runAsync(() async {
        unawaited(maybeShowKahf(context, onTop: () => onTop, now: friday));
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('elle s\'affiche une fois', (tester) async {
      await open(tester);
      expect(find.text('Lire la sourate'), findsOneWidget);
      expect(appSettings.kahfPopupShownDay, '2026-12-25');
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.byType(KahfDialog), findsNothing);
    });

    testWidgets('elle attend si une autre page est ouverte', (tester) async {
      await open(tester, onTop: false);
      expect(find.byType(KahfDialog), findsNothing);
      expect(appSettings.kahfPopupShownDay, isNull);
    });

    testWidgets('pas si le défi est coupé dans l\'Administration', (
      tester,
    ) async {
      challengeControl.apply({
        'format': 1,
        'builtin': {
          'kahf': {'enabled': false},
        },
      });
      await open(tester);
      expect(find.byType(KahfDialog), findsNothing);
    });

    testWidgets('pas si la sourate est lue depuis jeudi soir', (tester) async {
      final sura = text.suras[17];
      final first = text.indexOf(18, sura.verses.first.number);
      await tester.runAsync(
        () => wirdStore.recordRead(
          appSettings.riwaya,
          text,
          [for (var i = 0; i < sura.verses.length; i++) first + i],
          advance: false,
          on: thursday,
        ),
      );
      await open(tester);
      expect(find.byType(KahfDialog), findsNothing);
    });
  });

  for (final lang in ['ar', 'fr', 'en']) {
    testWidgets('le rappel s\'active dans la fenêtre ($lang)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2000);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final shot = GlobalKey();
      final quran = Future.value(loadQuran(hafsDocx));
      var on = false;
      await tester.pumpWidget(
        app(
          lang,
          StatefulBuilder(
            builder: (context, setState) => KahfDialog(
              riwaya: Riwaya.hafs,
              quran: quran,
              canRemind: true,
              reminderOn: on,
              onRemind: (v) => setState(() => on = v),
            ),
          ),
          shot: shot,
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(KahfDialog)));
      final shown = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => bare(t.data ?? t.textSpan?.toPlainText() ?? ''));
      expect(shown.where((t) => t.contains('عوجا')), hasLength(1));
      final out = Platform.environment['KAHF_SHOT'];
      if (out != null) {
        await tester.runAsync(() async {
          final b =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 2.75);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$out-$lang.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
      // Sans les vraies polices, le texte est plus haut que l'écran.
      await tester.ensureVisible(find.text(l10n.kahfPopupRemind));
      await tester.tap(find.text(l10n.kahfPopupRemind));
      await tester.pumpAndSettle();
      expect(on, isTrue);
      expect(find.text(l10n.kahfPopupReminderOn('10:00')), findsOneWidget);
    });
  }
}
