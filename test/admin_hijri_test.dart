import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/official_hijri.dart';
import 'package:imtidad/src/review/admin_hijri_tab.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Map<String, Object?> doc(Map<String, String> ma) => {
    'format': 1,
    'countries': {'MA': ma},
  };
  tearDown(() => officialHijri.apply(doc({})));

  test('mois proposé : 29 ou 30 jours après le dernier', () {
    final rajab = OfficialMonth(1448, 7, DateTime.utc(2026, 12, 11));
    final c = nextHijriChoice([rajab], DateTime(2027, 1, 8))!;
    expect(c.options.map((m) => '${m.key} ${m.startLabel}'), [
      '1448-08 2027-01-09',
      '1448-08 2027-01-10',
    ]);
    // Déjà fixé : rien à proposer avant le début du mois.
    expect(nextHijriChoice([rajab], DateTime(2026, 12, 10)), isNull);
    // Aucune date, ou trop ancienne : mois en cours du calendrier calculé.
    for (final months in [
      <OfficialMonth>[],
      [rajab],
    ]) {
      final n = nextHijriChoice(months, DateTime(2027, 6, 1))!;
      expect(n.computed, isTrue);
      expect(n.options, hasLength(4));
    }
    // Fin d'année hégirienne.
    final last = OfficialMonth(1448, 12, DateTime.utc(2027, 5, 8));
    expect(
      nextHijriChoice([last], DateTime(2027, 6, 1))!.options.first.key,
      '1449-01',
    );
  });

  testWidgets('fixer puis retirer une date, après confirmation', (
    tester,
  ) async {
    officialHijri.apply(doc({'1448-07': '2026-12-11'}));
    final saved = <String>[];
    Future<void> save(
      String country,
      OfficialMonth m, {
      bool remove = false,
    }) async {
      saved.add('$country ${m.key} ${m.startLabel} $remove');
      officialHijri.apply(
        doc({'1448-07': '2026-12-11', if (!remove) m.key: m.startLabel}),
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AdminHijriTab(save: save, now: DateTime(2027, 1, 8)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quand commence Chaabane 1448 ?'), findsOneWidget);
    await tester.tap(find.text('dimanche 10 janvier 2027'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    await tester.tap(find.text('Fixer'));
    await tester.pumpAndSettle();
    expect(saved, ['MA 1448-08 2027-01-10 false']);
    expect(find.text('Quand commence Chaabane 1448 ?'), findsNothing);
    await tester.ensureVisible(find.byIcon(Icons.delete_outline));
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer cette date'));
    await tester.pumpAndSettle();
    expect(saved.last, 'MA 1448-08 2027-01-10 true');
    expect(find.text('Quand commence Chaabane 1448 ?'), findsOneWidget);
  });
}
