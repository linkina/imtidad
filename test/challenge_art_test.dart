import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/soft_tones.dart';
import 'package:imtidad/src/app/theme.dart';
import 'package:imtidad/src/challenges/challenge_art.dart';
import 'package:imtidad/src/challenges/challenge_card.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/challenges_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('défis terminés à la fin, ordre gardé', () {
    final ids = [
      ChallengeId.kahf,
      ChallengeId.mulk,
      ChallengeId.salawat,
      ChallengeId.kursi,
    ];
    final done = {ChallengeId.kahf, ChallengeId.salawat};
    expect(doneLast(ids, done.contains), [
      ChallengeId.mulk,
      ChallengeId.kursi,
      ChallengeId.kahf,
      ChallengeId.salawat,
    ]);
  });

  Future<void> pump(
    WidgetTester tester,
    ChallengeId id, {
    String lang = 'fr',
    bool dark = false,
    bool done = false,
    double scale = 1,
    double? ratio = 0,
    VoidCallback? onTap,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: dark ? buildDarkTheme() : buildLightTheme(),
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context);
            return Center(
              child: ChallengeCard(
                art: challengeArt(id),
                tone: challengeTone(id),
                title: challengeName(l10n, id),
                when: challengeWhen(l10n, id),
                count: l10n.challengeVerses(done ? 110 : 0, 110),
                ratio: ratio,
                done: done,
                action: l10n.challengeRead,
                icon: Icons.menu_book,
                width: 260,
                onTap: onTap ?? () {},
              ),
            );
          },
        ),
      ),
    ),
  );

  testWidgets('toutes les cartes tiennent, même en grand texte', (
    tester,
  ) async {
    for (final id in ChallengeId.values) {
      for (final lang in ['ar', 'fr', 'en']) {
        for (final done in [false, true]) {
          for (final scale in [1.0, 1.5]) {
            await pump(
              tester,
              id,
              lang: lang,
              dark: done,
              done: done,
              scale: scale,
            );
            expect(tester.takeException(), isNull, reason: '$id $lang $scale');
          }
        }
      }
    }
  });

  testWidgets('en cours : barre et bouton ; terminé : coche et pastille', (
    tester,
  ) async {
    var taps = 0;
    await pump(tester, ChallengeId.kahf, ratio: 0.4, onTap: () => taps++);
    expect(find.text('Lire'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.4);
    await tester.tap(find.text('Lire'));
    expect(taps, 1);

    await pump(tester, ChallengeId.kahf, ratio: 1, done: true);
    expect(find.text('Lire'), findsNothing);
    expect(find.text('Terminé'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));
  });

  testWidgets('sans nombre à atteindre : pas de barre', (tester) async {
    await pump(tester, ChallengeId.sacredTasbih, ratio: null);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
