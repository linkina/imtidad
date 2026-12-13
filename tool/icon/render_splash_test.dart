// Génère en haute définition le logo de l'écran d'ouverture (Android 12+)
// et celui de la présentation, avec le même dessin que icon.html :
// « امتداد » en ruqʿa (Aref Ruqaa, OFL) sur un trait doré, or sur émeraude.
//
//   flutter test tool/icon/render_splash_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gold = Color(0xFFE9C46A);

/// Dessine le logo dans un carré de 512 × 512 (unités de icon.html).
/// [round] : fond émeraude rond, sinon carré plein.
void _paintLogo(Canvas canvas, {required bool round}) {
  const center = Offset(256, 256);
  final bg = Paint()
    ..shader = ui.Gradient.radial(
      const Offset(256, 204.8),
      384,
      const [Color(0xFF127A62), Color(0xFF0B5D4B), Color(0xFF08473A)],
      const [0, 0.7, 1],
    );
  if (round) {
    canvas.drawCircle(center, 256, bg);
  } else {
    canvas.drawRect(const Rect.fromLTWH(0, 0, 512, 512), bg);
  }
  final tp = TextPainter(
    text: const TextSpan(
      text: 'امتداد',
      style: TextStyle(
        fontFamily: 'Ruqaa',
        fontWeight: FontWeight.w700,
        fontSize: 168,
        color: _gold,
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  tp.paint(canvas, Offset(256 - tp.width / 2, 292 - baseline));
  final line = Paint()
    ..color = _gold
    ..strokeWidth = 8
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(126, 342), const Offset(436, 342), line);
  final dot = Paint()..color = _gold;
  canvas.drawCircle(const Offset(442, 342), 12, dot);
  for (final x in [102.0, 80.0, 58.0]) {
    canvas.drawCircle(Offset(x, 342), 7, dot);
  }
}

Future<void> _save(int size, double logoScale, bool round, String path) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final k = size * logoScale / 512;
  canvas.translate(size * (1 - logoScale) / 2, size * (1 - logoScale) / 2);
  canvas.scale(k);
  _paintLogo(canvas, round: round);
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  testWidgets('logos HD', (t) async {
    await t.runAsync(() async {
      final bytes = File('assets/fonts/aref-ruqaa-bold.ttf').readAsBytesSync();
      await (FontLoader(
        'Ruqaa',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      // Écran d'ouverture d'Android 12+ : icône sans fond système de
      // 288 dp, dont le dessin tient dans un cercle de 192 dp (2/3).
      const res = 'android/app/src/main/res';
      for (final (d, px) in [
        ('mdpi', 288),
        ('hdpi', 432),
        ('xhdpi', 576),
        ('xxhdpi', 864),
        ('xxxhdpi', 1152),
      ]) {
        await _save(px, 2 / 3, true, '$res/drawable-$d/splash_logo.png');
      }
      // Logo de la présentation (affiché dans un cercle de 132 dp).
      await _save(768, 1, false, 'assets/images/logo.png');
    });
  });
}
