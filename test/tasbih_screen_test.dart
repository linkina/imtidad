import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/adhkar/adhkar_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  // Texte de test, pas un vrai dhikr. Assez long pour dépasser trois lignes.
  final long = 'texte B ${'mot ' * 60}fin';

  Future<void> open(WidgetTester tester, String name) async {
    tester.view.physicalSize = const Size(411, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase(name);
      adhkarStore = await AdhkarStore.open(db);
      await adhkarStore.addTasbihItem(label: 'texte A', goal: 3, select: false);
      await adhkarStore.addTasbihItem(label: long, goal: 7, select: false);
    });
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TasbihScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.text('Mes dhikr'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, label).last);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("le dhikr choisi s'affiche tout de suite sur la page", (
    tester,
  ) async {
    await open(tester, 's1.db');
    expect(find.text('Tasbih libre'), findsOneWidget);
    await choose(tester, 'texte A');
    expect(find.text('texte A'), findsOneWidget);
    expect(find.text('Tasbih libre'), findsNothing);
    expect(find.text('0 / 3'), findsOneWidget);

    await choose(tester, 'Tasbih libre');
    expect(find.text('texte A'), findsNothing);
    expect(find.text('Tasbih libre'), findsOneWidget);
  });

  testWidgets('un long dhikr est affiché en entier, le compteur reste rond', (
    tester,
  ) async {
    await open(tester, 's2.db');
    await choose(tester, long);
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    await tester.tap(find.text('0 / 7'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 7'), findsOneWidget);
    expect(find.text(long), findsOneWidget);
    final ring = tester.getRect(find.byType(CircularProgressIndicator));
    expect(ring.width, closeTo(ring.height, 0.1));
    expect(tester.takeException(), isNull);
  });
}
