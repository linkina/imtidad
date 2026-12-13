import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/adhkar/my_adhkar_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

Widget app(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  testWidgets('la page montre tous mes adkar, rangés par moment, et se met '
      'à jour', (tester) async {
    late AdhkarStore store;
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('p1.db');
      store = await AdhkarStore.open(db);
      // Textes de test, pas de vrais adkar.
      await store.addTasbihItem(label: 'texte A', goal: 3, select: false);
      await store.addTasbihItem(
        label: 'texte B',
        goal: 1,
        fadl: 'bienfaits B',
        place: MyDhikrPlace.sleep,
        select: false,
      );
    });
    adhkarStore = store;
    await tester.pumpWidget(app(const MyAdhkarListScreen()));
    await tester.pumpAndSettle();
    expect(find.text('texte A'), findsOneWidget);
    expect(find.text('texte B'), findsOneWidget);
    expect(find.text('bienfaits B'), findsOneWidget);
    expect(find.text('Libre'), findsOneWidget);
    expect(find.text('Avant de dormir'), findsOneWidget);
    expect(find.text('Matin'), findsNothing);

    await tester.runAsync(
      () => store.addTasbihItem(
        label: 'texte C',
        goal: 1,
        place: MyDhikrPlace.morning,
        select: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('texte C'), findsOneWidget);
    expect(find.text('Matin'), findsOneWidget);
  });

  testWidgets("l'encadré compte mes adkar et ouvre la page", (tester) async {
    late AdhkarStore store;
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('p2.db');
      store = await AdhkarStore.open(db);
      await store.addTasbihItem(label: 'texte A', goal: 3, select: false);
      await store.addTasbihItem(label: 'texte B', goal: 3, select: false);
    });
    adhkarStore = store;
    await tester.pumpWidget(app(const Scaffold(body: MyAdhkarCard())));
    expect(find.text('2 adkar · 0 / 2 faits'), findsOneWidget);
    await tester.tap(find.text('Mes adkar'));
    await tester.pumpAndSettle();
    expect(find.byType(MyAdhkarListScreen), findsOneWidget);
    expect(find.text('texte A'), findsOneWidget);
  });
}
