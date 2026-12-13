import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/intro_splash.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('le logo grandit sur fond vert, puis laisse place à l’app', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(home: IntroSplash(child: Text('app'))),
    );
    final splash = find.byKey(const ValueKey('intro-splash'));
    expect(splash, findsOneWidget);
    double scale() => t
        .widget<Transform>(
          find.descendant(of: splash, matching: find.byType(Transform)),
        )
        .transform
        .entry(0, 0);
    final start = scale();
    await t.pump(const Duration(milliseconds: 1500));
    expect(scale(), greaterThan(start * 3));
    // Le logo reste affiché deux secondes de plus.
    await t.pump(const Duration(milliseconds: 2000));
    expect(splash, findsOneWidget);
    await t.pump(const Duration(milliseconds: 800));
    expect(splash, findsNothing);
    expect(find.text('app'), findsOneWidget);

    // Une seule fois par lancement.
    await t.pumpWidget(
      const MaterialApp(home: IntroSplash(child: Text('encore'))),
    );
    expect(splash, findsNothing);
  });
}
