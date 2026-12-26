import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/adhkar/adhkar_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  // Texte de test, pas un vrai dhikr. Assez long pour dépasser trois lignes.
  final long = 'texte B ${'mot ' * 60}fin';

  // Lu une fois, hors du temps simulé des tests : le résultat est partagé.
  late AdhkarData data;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    data = await AdhkarData.load();
  });

  Future<void> open(
    WidgetTester tester,
    String name, {
    Size size = const Size(411, 800),
  }) async {
    tester.view.physicalSize = size;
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
    final row = find.widgetWithText(ListTile, label).last;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("le dhikr choisi s'affiche tout de suite sur la page", (
    tester,
  ) async {
    await open(tester, 's1.db');
    expect(find.text('Tasbih libre'), findsNothing);
    await choose(tester, 'texte A');
    expect(find.text('texte A'), findsOneWidget);
    expect(find.text('Tasbih libre'), findsNothing);
    expect(find.text('0 / 3'), findsOneWidget);

    await choose(tester, 'Tasbih libre');
    expect(find.text('texte A'), findsNothing);
    expect(find.text('Tasbih libre'), findsNothing, reason: 'libre : rien');
    expect(find.text('Mes dhikr'), findsOneWidget);
  });

  testWidgets('le texte suit le choix entre mes dhikr et la liste vérifiée', (
    tester,
  ) async {
    // Le texte vérifié est lu dans le fichier de l'app, jamais recopié ici.
    final verified = data.items.firstWhere((d) => d.quran == null);
    await open(tester, 's3.db');
    await tester.runAsync(
      () => adhkarStore.addTasbihItem(
        dhikrKey: verified.key,
        goal: verified.count,
        select: false,
      ),
    );
    await tester.pumpAndSettle();
    await choose(tester, 'texte A');
    expect(find.text('texte A'), findsOneWidget);
    await choose(tester, verified.ar);
    expect(find.text(verified.ar), findsOneWidget);
    expect(find.text('texte A'), findsNothing);
    await choose(tester, 'texte A');
    expect(find.text('texte A'), findsOneWidget);
    expect(find.text(verified.ar), findsNothing);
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

  for (final size in const [Size(411, 850), Size(411, 640), Size(1200, 500)]) {
    testWidgets('le rond ne recouvre jamais un long texte ($size)', (
      tester,
    ) async {
      await open(tester, 's4-$size.db', size: size);
      await choose(tester, long);
      expect(tester.takeException(), isNull);
      final card = tester.getRect(
        find.ancestor(of: find.text(long), matching: find.byType(Card)),
      );
      final ring = tester.getRect(find.byType(CircularProgressIndicator));
      expect(ring.top, greaterThan(card.bottom));
      expect(ring.height, inInclusiveRange(130, 180));
      expect(card.height, greaterThan(100), reason: 'le texte reste lisible');
    });
  }
}
