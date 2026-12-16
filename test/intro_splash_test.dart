import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/intro_splash.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('le nom, puis le trait, puis les trois points, puis l’app', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(home: IntroSplash(child: Text('app'))),
    );
    final splash = find.byKey(const ValueKey('intro-splash'));
    expect(splash, findsOneWidget);
    bool shown(String key) => t
        .widget<Visibility>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Visibility),
          ),
        )
        .visible;
    const parts = [
      'intro-name',
      'intro-line',
      'intro-dot-0',
      'intro-dot-1',
      'intro-dot-2',
    ];
    // Au départ : rien que le fond vert.
    expect(parts.where(shown), isEmpty);
    // Le nom s'écrit d'abord.
    await t.pump(const Duration(milliseconds: 800));
    expect(parts.where(shown), ['intro-name']);
    // Puis le trait.
    await t.pump(const Duration(milliseconds: 1200));
    expect(parts.where(shown), ['intro-name', 'intro-line']);
    // Puis les points, un par un.
    await t.pump(const Duration(milliseconds: 650));
    expect(parts.where(shown), ['intro-name', 'intro-line', 'intro-dot-0']);
    await t.pump(const Duration(milliseconds: 800));
    expect(parts.where(shown), parts);
    // Le logo reste affiché, puis laisse place à l'app.
    await t.pump(const Duration(milliseconds: 500));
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
