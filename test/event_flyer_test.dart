import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/events/event_flyer.dart';
import 'package:imtidad/src/events/event_flyer_art.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> open(WidgetTester tester, Size size, {double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: EventFlyer(
            scene: EventScene.hangingStars,
            label: 'Un petit titre assez long pour passer sur deux lignes',
            title: 'Un grand titre assez long lui aussi',
            frame: const FlyerPanel(child: SizedBox(height: 600)),
            body: 'Texte',
            primary: EventFlyerAction('Agir', () {}, icon: Icons.check),
            reminder: FlyerSwitch(
              label: 'Rappel',
              value: true,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('le bouton reste visible sous un long contenu', (tester) async {
    await open(tester, const Size(360, 640));
    expect(find.text('Agir').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.close).hitTestable(), findsOneWidget);
  });

  testWidgets('petit écran, gros caractères', (tester) async {
    await open(tester, const Size(320, 568), scale: 1.6);
    expect(find.text('Agir').hitTestable(), findsOneWidget);
  });

  testWidgets('en paysage, tout défile jusqu\'au bouton', (tester) async {
    await open(tester, const Size(740, 360));
    await tester.ensureVisible(find.text('Agir'));
    expect(find.text('Agir').hitTestable(), findsOneWidget);
  });

  testWidgets('chaque dessin se peint, en clair et en sombre', (tester) async {
    for (final b in Brightness.values) {
      for (final s in EventScene.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: b),
            home: EventFlyer(scene: s, title: 'Titre'),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
