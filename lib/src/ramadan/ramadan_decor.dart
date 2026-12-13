import 'package:material_ui/material_ui.dart';

import '../app/settings.dart';
import 'ramadan_wird.dart';

/// Décor de Ramadan, pendant le mois seulement, si le réglage est activé :
/// une guirlande de lumières en haut de l'écran, et des fanous en filigrane
/// très léger dans la page, pour ne rien cacher. Dessinés ici (pas
/// d'image), et sans effet sur les appuis.
class RamadanDecor extends StatelessWidget {
  const RamadanDecor({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final on = appSettings.ramadanDecor && currentRamadan() != null;
        if (!on) return child;
        final top = MediaQuery.paddingOf(context).top;
        return Stack(
          children: [
            child,
            // Les pages ont un fond opaque : les fanous sont peints
            // par-dessus, assez pâles pour rester en arrière-plan.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: RamadanBackdropPainter(
                    dark: Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 0,
              start: 0,
              end: 0,
              height: top + 46,
              child: IgnorePointer(
                child: CustomPaint(painter: RamadanDecorPainter(top: top)),
              ),
            ),
          ],
        );
      },
    );
  }
}

class RamadanDecorPainter extends CustomPainter {
  RamadanDecorPainter({required this.top});

  /// Hauteur de la barre d'état : la guirlande pend juste en dessous.
  final double top;

  static const _gold = Color(0xFFC9A227);
  static const _lights = [
    Color(0xFFE9C46A),
    Color(0xFFF4A261),
    Color(0xFF8ECAE6),
    Color(0xFFE9C46A),
    Color(0xFFB5E48C),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final y0 = top + 2;
    const sag = 10.0;
    // Fil de la guirlande, en légère courbe.
    final wire = Path()
      ..moveTo(0, y0)
      ..quadraticBezierTo(w / 2, y0 + 2 * sag, w, y0);
    canvas.drawPath(
      wire,
      Paint()
        ..color = _gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Ampoules le long du fil.
    final count = (w / 26).floor();
    for (var i = 1; i < count; i++) {
      final t = i / count;
      final x = t * w;
      final y = y0 + 2 * sag * 2 * t * (1 - t) + 4;
      final c = _lights[i % _lights.length];
      canvas.drawCircle(
        Offset(x, y),
        5,
        Paint()
          ..color = c.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(Offset(x, y), 2.4, Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(RamadanDecorPainter old) => old.top != top;
}

/// Fanous en filigrane dans la page, sur les côtés et en bas.
class RamadanBackdropPainter extends CustomPainter {
  RamadanBackdropPainter({required this.dark});

  final bool dark;

  /// Opacité des fanous : assez pâle pour que le texte reste lisible.
  double get opacity => dark ? 0.07 : 0.09;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Un seul calque transparent : les parties qui se recouvrent ne
    // foncent pas.
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    drawLantern(canvas, Offset(w * 0.1, h * 0.28), 4);
    drawLantern(canvas, Offset(w * 0.9, h * 0.5), 5);
    drawLantern(canvas, Offset(w * 0.22, h * 0.72), 3.5);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RamadanBackdropPainter old) => old.dark != dark;
}

const _lanternGold = Color(0xFFC9A227);
const _lanternGlass = Color(0xFFF6D365);

/// Fanous suspendu au point [hook], de taille relative [s], à l'opacité
/// [opacity].
void drawLantern(Canvas canvas, Offset hook, double s, {double opacity = 1}) {
  final goldColor = _lanternGold.withValues(alpha: opacity);
  final glass = _lanternGlass.withValues(alpha: opacity);
  final gold = Paint()..color = goldColor;
  final line = Paint()
    ..color = goldColor
    ..strokeWidth = s;
  final cx = hook.dx;
  final chain = 8 * s;
  canvas.drawLine(hook, Offset(cx, hook.dy + chain), line);
  final top = hook.dy + chain;
  // Anneau et chapeau.
  canvas.drawCircle(
    Offset(cx, top + 1.5 * s),
    1.6 * s,
    Paint()
      ..color = goldColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s,
  );
  final cap = Path()
    ..moveTo(cx - 4 * s, top + 7 * s)
    ..lineTo(cx, top + 3 * s)
    ..lineTo(cx + 4 * s, top + 7 * s)
    ..close();
  canvas.drawPath(cap, gold);
  // Corps : verre lumineux entre deux montants.
  final body = Path()
    ..moveTo(cx - 4 * s, top + 7 * s)
    ..lineTo(cx + 4 * s, top + 7 * s)
    ..lineTo(cx + 6 * s, top + 15 * s)
    ..lineTo(cx + 4 * s, top + 23 * s)
    ..lineTo(cx - 4 * s, top + 23 * s)
    ..lineTo(cx - 6 * s, top + 15 * s)
    ..close();
  canvas.drawPath(
    body,
    Paint()
      ..color = _lanternGlass.withValues(alpha: 0.5 * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * s),
  );
  canvas.drawPath(body, Paint()..color = glass);
  canvas.drawPath(
    body,
    Paint()
      ..color = goldColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * s,
  );
  canvas.drawLine(Offset(cx, top + 7 * s), Offset(cx, top + 23 * s), line);
  // Base et petit pompon.
  canvas.drawRect(
    Rect.fromLTWH(cx - 4.5 * s, top + 23 * s, 9 * s, 2.5 * s),
    gold,
  );
  final tip = Path()
    ..moveTo(cx - 2 * s, top + 25.5 * s)
    ..lineTo(cx + 2 * s, top + 25.5 * s)
    ..lineTo(cx, top + 29 * s)
    ..close();
  canvas.drawPath(tip, gold);
}
