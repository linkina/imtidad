import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:imtidad/src/app/imtidad_app.dart';

void main() {
  testWidgets('arabe : interface de droite à gauche', (tester) async {
    await tester.pumpWidget(const ImtidadApp(locale: Locale('ar')));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(Scaffold));
    expect(Directionality.of(ctx), TextDirection.rtl);
    expect(find.text('مرحبًا'), findsOneWidget);
  });

  testWidgets('français : interface de gauche à droite', (tester) async {
    await tester.pumpWidget(const ImtidadApp(locale: Locale('fr')));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(Scaffold));
    expect(Directionality.of(ctx), TextDirection.ltr);
    expect(find.text('Bienvenue'), findsOneWidget);
  });

  testWidgets('anglais : interface de gauche à droite', (tester) async {
    await tester.pumpWidget(const ImtidadApp(locale: Locale('en')));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(Scaffold));
    expect(Directionality.of(ctx), TextDirection.ltr);
    expect(find.text('Welcome'), findsOneWidget);
  });
}
