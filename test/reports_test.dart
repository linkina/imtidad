import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/reports/reports.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('encadré : raison obligatoire, précisions pour « Autre »', (
    tester,
  ) async {
    final sent = <Report>[];
    Reports.send = (r) async {
      sent.add(r);
      return true;
    };
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: ReportButton(
            kind: ReportKind.verse,
            target: '2:255',
            title: 'Al-Baqara 2:255',
            riwaya: 'hafs',
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await tester.pumpAndSettle();

    FilledButton send() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Envoyer'),
    );
    expect(send().onPressed, isNull);

    await tester.tap(find.text('Autre'));
    await tester.pump();
    expect(send().onPressed, isNull); // précisions obligatoires

    await tester.tap(find.text('Erreur de numéro ou de découpage du verset'));
    await tester.pump();
    expect(send().onPressed, isNotNull);
    await tester.enterText(
      find.byType(TextField),
      '  la fin du verset manque ',
    );
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();

    expect(sent.single.reason, ReportReason.verseSplit);
    expect(sent.single.details, 'la fin du verset manque');
    expect(sent.single.toMap('u')['riwaya'], 'hafs');
    expect(find.text('Merci, le signalement a été envoyé.'), findsOneWidget);
  });

  test('raisons par type', () {
    expect(
      ReportReason.forKind(ReportKind.member),
      contains(ReportReason.memberParts),
    );
    for (final k in ReportKind.values) {
      expect(ReportReason.forKind(k).last, ReportReason.other);
    }
  });
}
