import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/challenges/challenge_control.dart';
import 'package:imtidad/src/review/admin_challenges_tab.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => challengeControl.apply({'format': 1}));

  test('la fenêtre des jours blancs se coupe comme un défi', () {
    final now = DateTime(2026, 12, 22);
    expect(challengeControl.allows(ChallengeControl.whiteDaysId, now), isTrue);
    challengeControl.apply({
      'format': 1,
      'builtin': {
        'whiteDays': {'enabled': false},
      },
    });
    expect(challengeControl.allows(ChallengeControl.whiteDaysId, now), isFalse);
  });

  testWidgets('l\'onglet Défis enregistre l\'interrupteur touché', (
    tester,
  ) async {
    challengeControl.apply({
      'format': 1,
      'builtin': {
        'kahf': {'enabled': false},
      },
    });
    final saved = <(String, bool, bool)>[];
    Future<void> save(String id, bool enabled, {bool custom = false}) async {
      saved.add((id, enabled, custom));
      challengeControl.apply({
        'format': 1,
        'builtin': {
          id: {'enabled': enabled},
        },
      });
    }

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AdminChallengesTab(save: save)),
      ),
    );
    await tester.pumpAndSettle();
    final kahf = find.widgetWithText(SwitchListTile, 'Sourate Al-Kahf');
    expect(kahf, findsOneWidget);
    expect(tester.widget<SwitchListTile>(kahf).value, isFalse);
    await tester.tap(kahf);
    await tester.pumpAndSettle();
    expect(saved, [('kahf', true, false)]);
    expect(tester.widget<SwitchListTile>(kahf).value, isTrue);
    await tester.scrollUntilVisible(find.text('Fenêtre des jours blancs'), 200);
    expect(find.text('Fenêtre des jours blancs'), findsOneWidget);
  });
}
