import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/app/share.dart';
import 'package:imtidad/src/app/theme.dart';
import 'package:imtidad/src/guide/guide_art.dart';
import 'package:imtidad/src/guide/guide_screen.dart';
import 'package:imtidad/src/guide/guide_topics.dart';
import 'package:imtidad/src/more/more_screen.dart';
import 'package:imtidad/src/more/sections_screen.dart';
import 'package:imtidad/src/more/settings_screen.dart';
import 'package:imtidad/src/review/review_progress.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget app(Widget home, {String lang = 'fr', double textScale = 1}) =>
    MaterialApp(
      theme: buildLightTheme(),
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    );

void phone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    appSettings = await AppSettings.open();
    reviewProgress = await ReviewProgress.open();
  });

  // Hauteur assez grande pour construire toutes les étapes : un débordement
  // dans un dessin fait échouer le test.
  for (final lang in ['ar', 'fr', 'en']) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('toutes les fiches tiennent sur un petit téléphone '
          '($lang, texte ×$scale)', (tester) async {
        phone(tester, const Size(320, 8000));
        await tester.pumpWidget(
          app(const GuideScreen(), lang: lang, textScale: scale),
        );
        expect(tester.takeException(), isNull);
        final l10n = lookupAppLocalizations(Locale(lang));
        for (final topic in GuideTopic.values) {
          await tester.pumpWidget(
            app(
              GuideTopicScreen(topic, key: ValueKey(topic)),
              lang: lang,
              textScale: scale,
            ),
          );
          expect(tester.takeException(), isNull, reason: topic.name);
          final steps = topic.steps(l10n);
          expect(steps.length, inInclusiveRange(3, 7), reason: topic.name);
          expect(find.byType(ArtFrame), findsNWidgets(steps.length));
          for (final s in steps) {
            expect(find.text(s.body), findsOneWidget);
            expect(s.body, isNot(contains('{')));
          }
        }
      });
    }
  }

  testWidgets('Plus → guide → fiche → suite et Essayer', (tester) async {
    phone(tester, const Size(400, 3000));
    await tester.pumpWidget(app(const MoreScreen()));
    await tester.tap(find.text("Guide d'utilisation"));
    await tester.pumpAndSettle();
    // Les sections et les widgets ont leur propre tuile, dès le sommaire.
    expect(find.text('Widgets'), findsOneWidget);
    expect(find.text('Nous contacter'), findsOneWidget);
    await tester.tap(find.text('Mes sections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Essayer'));
    await tester.pumpAndSettle();
    expect(find.byType(SectionsScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suite\u00a0: Mushaf'));
    await tester.pumpAndSettle();
    expect(find.text('Tourne les pages'), findsOneWidget);
    // La fiche suivante remplace la précédente : retour direct au sommaire.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(GuideScreen), findsOneWidget);
  });

  testWidgets("« Partager l'app » est dans Plus, pas dans Réglages", (
    tester,
  ) async {
    phone(tester, const Size(400, 3000));
    final calls = <MethodCall>[];
    const channel = MethodChannel('imtidad/device');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(app(const MoreScreen()));
    await tester.tap(find.text("Partager l'app"));
    await tester.pumpAndSettle();
    final share = calls.singleWhere((c) => c.method == 'share');
    expect('${share.arguments}', contains(appShareUrl));
    await tester.tap(find.text('Réglages'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text("Partager l'app"), findsNothing);
  });

  testWidgets("« Noter l'app » dans Plus ouvre la page Google Play", (
    tester,
  ) async {
    phone(tester, const Size(400, 3000));
    final calls = <MethodCall>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(app(const MoreScreen()));
    await tester.tap(find.text("Noter l'app"));
    await tester.pumpAndSettle();
    final launch = calls.singleWhere((c) => c.method == 'launch');
    expect('${launch.arguments}', contains(appShareUrl));
  });
}
