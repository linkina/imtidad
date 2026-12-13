import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/ramadan/ramadan_decor.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('décor de Ramadan : lumières en haut, fanous dans le fond '
        '(${dark ? 'sombre' : 'clair'})', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(400, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: RepaintBoundary(
            key: key,
            child: Stack(
              children: [
                RamadanPageBackdrop(
                  background: dark ? Colors.black : Colors.white,
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: AppBar(title: const Text('Accueil')),
                    body: ListView(
                      children: [
                        for (var i = 0; i < 20; i++)
                          i % 4 == 1
                              ? const Card(
                                  child: SizedBox(height: 48, width: 300),
                                )
                              : ListTile(title: Text('Ligne de contenu $i')),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 70,
                  child: CustomPaint(painter: RamadanDecorPainter(top: 24)),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Ligne de contenu 0'), findsOneWidget);
      final out = Platform.environment['DECOR_SHOT'];
      if (out != null) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$out/decor-${dark ? 'dark' : 'light'}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      await tester.binding.setSurfaceSize(null);
    });
  }
}
