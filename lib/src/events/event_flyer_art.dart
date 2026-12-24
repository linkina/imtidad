import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'event_flyer.dart' show EventFlyerColors;

/// Dessin placé dans l'arche d'une annonce.
enum EventScene {
  /// Mosquée et croissant (vendredi, défis).
  mosque,

  /// Pleine lune sur les dunes (jours blancs).
  fullMoon,

  /// Lanternes et croissant (Ramadan).
  lanterns,

  /// Croissant et étoile (mois sacrés, Achoura).
  crescentStar,

  /// Ciel étoilé (dix dernières nuits).
  starryNight,

  /// Étoiles suspendues autour de la mosquée (Aïd al-Fitr).
  festive,

  /// La Kaaba (Dhou al-Hijja, Aïd al-Adha).
  kaaba,

  /// Le mont Arafa.
  mountain,
}

const _cream = Color(0xFFFFF8EA);
const _gold = Color(0xFFE8C37C);

/// Arche en haut de l'annonce : ciel bleu-vert, dessin clair, brume en bas
/// et vagues de part et d'autre.
class FlyerArchPainter extends CustomPainter {
  const FlyerArchPainter(this.scene, this.colors);

  final EventScene scene;
  final EventFlyerColors colors;

  static const _w = 116.0;
  static const _h = 122.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    void wave(double y0, double y1, double alpha, bool flip) {
      double x(double f) => flip ? w * (1 - f) : w * f;
      final path = Path()
        ..moveTo(x(0), y0 + 10)
        ..cubicTo(x(0.2), y0 - 28, x(0.38), y1, x(0.62), y1)
        ..cubicTo(x(0.74), y1, x(0.86), y1 + 10, x(1), size.height)
        ..lineTo(x(0), size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.wave.withValues(alpha: alpha),
              colors.wave.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTRB(0, y0 - 20, w, size.height)),
      );
    }

    wave(92, 116, 0.18, false);
    canvas.save();
    canvas.translate((w - _w) / 2, 16);
    _arch(canvas);
    canvas.restore();
    wave(94, 122, 0.30, true);
  }

  void _arch(Canvas canvas) {
    final arch = Path()
      ..moveTo(0, _h)
      ..lineTo(0, _h * 0.52)
      ..cubicTo(0, _h * 0.22, _w * 0.36, _h * 0.17, _w / 2, 0)
      ..cubicTo(_w * 0.64, _h * 0.17, _w, _h * 0.22, _w, _h * 0.52)
      ..lineTo(_w, _h);
    const box = Rect.fromLTWH(0, 0, _w, _h);
    canvas.saveLayer(box.inflate(4), Paint());
    canvas.save();
    canvas.clipPath(arch);
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(0.5, -1),
          end: Alignment(-0.5, 1),
          colors: [Color(0xFF4FA3A4), Color(0xFF86C3BF), Color(0xFFF3E3C3)],
          stops: [0, 0.6, 1],
        ).createShader(box),
    );
    _scene(canvas);
    canvas.restore();
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Colors.white.withValues(alpha: 0.9),
    );
    // Le bas se perd dans la brume.
    canvas.drawRect(
      box.inflate(4),
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
          stops: [0, 0.76, 1],
        ).createShader(box),
    );
    canvas.restore();
  }

  void _scene(Canvas canvas) {
    const cx = _w / 2;
    switch (scene) {
      case EventScene.mosque:
        _mosque(canvas);
        _crescent(canvas, const Offset(cx, 42), 9);
      case EventScene.fullMoon:
        _stars(canvas, 5);
        for (final (r, a) in const [(34.0, 0.14), (27.0, 0.2)]) {
          canvas.drawCircle(
            const Offset(cx, 52),
            r,
            Paint()..color = _cream.withValues(alpha: a),
          );
        }
        canvas.drawCircle(const Offset(cx, 52), 20, Paint()..color = _cream);
        final sea = Paint()..color = _gold.withValues(alpha: 0.28);
        canvas.drawCircle(const Offset(cx - 7, 47), 4.5, sea);
        canvas.drawCircle(const Offset(cx + 6, 57), 3.4, sea);
        canvas.drawCircle(const Offset(cx + 7, 44), 2.2, sea);
        _dunes(canvas);
      case EventScene.lanterns:
        _crescent(canvas, const Offset(cx, 40), 12);
        _lantern(canvas, 26, 54, 1);
        _lantern(canvas, _w - 26, 54, 1);
        _mosque(canvas, scale: 0.72);
      case EventScene.crescentStar:
        _stars(canvas, 8);
        _crescent(canvas, const Offset(cx - 4, 60), 25);
        canvas.drawPath(
          star8(const Offset(cx + 9, 56), 9),
          Paint()..color = _gold,
        );
        _dunes(canvas);
      case EventScene.starryNight:
        _stars(canvas, 3, count: 26);
        for (final (o, r) in const [
          (Offset(cx, 40), 9.0),
          (Offset(cx - 28, 58), 5.0),
          (Offset(cx + 28, 56), 6.0),
        ]) {
          canvas.drawPath(star8(o, r), Paint()..color = _cream);
        }
        _mosque(canvas, scale: 0.8);
      case EventScene.festive:
        _mosque(canvas, scale: 0.85);
        _crescent(canvas, const Offset(cx, 36), 11);
        for (final (x, y, r) in const [
          (20.0, 62.0, 6.0),
          (36.0, 48.0, 4.6),
          (_w - 36, 48.0, 4.6),
          (_w - 20, 62.0, 6.0),
        ]) {
          canvas.drawLine(
            Offset(x, 0),
            Offset(x, y - r),
            Paint()
              ..color = _cream.withValues(alpha: 0.7)
              ..strokeWidth = 0.9,
          );
          canvas.drawPath(star8(Offset(x, y), r), Paint()..color = _cream);
        }
      case EventScene.kaaba:
        _crescent(canvas, const Offset(cx, 32), 7);
        _minaret(canvas, 21, 48);
        _minaret(canvas, _w - 21, 48);
        const k = Rect.fromLTRB(cx - 22, 60, cx + 22, 108);
        canvas.drawRect(k, Paint()..color = const Color(0xFF17393D));
        final band = Paint()..color = _gold;
        canvas.drawRect(const Rect.fromLTRB(cx - 22, 70, cx + 22, 74.5), band);
        canvas.drawRect(const Rect.fromLTRB(cx + 5, 86, cx + 14, 104), band);
        canvas.drawRect(
          const Rect.fromLTRB(0, 107, _w, _h),
          Paint()..color = _cream.withValues(alpha: 0.9),
        );
      case EventScene.mountain:
        canvas.drawCircle(
          const Offset(cx, 56),
          26,
          Paint()..color = _cream.withValues(alpha: 0.35),
        );
        _dunes(canvas);
        canvas.drawPath(
          Path()
            ..moveTo(12, _h)
            ..cubicTo(34, 100, 42, 74, cx, 72)
            ..cubicTo(_w - 42, 74, _w - 34, 100, _w - 12, _h)
            ..close(),
          Paint()..color = _cream,
        );
        canvas.drawRect(
          const Rect.fromLTRB(cx - 2.2, 54, cx + 2.2, 74),
          Paint()..color = _cream,
        );
    }
  }

  void _crescent(Canvas canvas, Offset c, double r) => canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.42, -r * 0.18),
          radius: r * 0.84,
        ),
      ),
    ),
    Paint()..color = _cream,
  );

  void _minaret(Canvas canvas, double x, double top) {
    final p = Paint()..color = _cream;
    canvas.drawRect(Rect.fromLTRB(x - 3.4, top + 9, x + 3.4, _h), p);
    canvas.drawRect(Rect.fromLTRB(x - 5, top + 15, x + 5, top + 17), p);
    canvas.drawCircle(Offset(x, top + 9), 4.2, p);
    canvas.drawRect(Rect.fromLTRB(x - 0.6, top, x + 0.6, top + 6), p);
  }

  void _mosque(Canvas canvas, {double scale = 1}) {
    canvas.save();
    canvas.translate(_w / 2, _h);
    canvas.scale(scale);
    canvas.translate(-_w / 2, -_h);
    const cx = _w / 2;
    final p = Paint()..color = _cream;
    canvas.drawPath(
      Path()
        ..moveTo(cx - 19, 98)
        ..cubicTo(cx - 27, 82, cx - 12, 72, cx, 62)
        ..cubicTo(cx + 12, 72, cx + 27, 82, cx + 19, 98)
        ..close(),
      p,
    );
    canvas.drawRect(const Rect.fromLTRB(cx - 0.8, 53, cx + 0.8, 64), p);
    canvas.drawCircle(const Offset(cx, 57), 1.8, p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(cx - 33, 99, cx + 33, _h),
        const Radius.circular(2),
      ),
      p,
    );
    _minaret(canvas, cx - 33, 76);
    _minaret(canvas, cx + 33, 76);
    canvas.restore();
  }

  void _lantern(Canvas canvas, double x, double y, double s) {
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, y),
      Paint()
        ..color = _cream.withValues(alpha: 0.8)
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      Offset(x, y + 13 * s),
      15 * s,
      Paint()..color = _gold.withValues(alpha: 0.22),
    );
    final cream = Paint()..color = _cream;
    canvas.drawPath(
      Path()
        ..moveTo(x - 5 * s, y + 6 * s)
        ..lineTo(x, y)
        ..lineTo(x + 5 * s, y + 6 * s)
        ..close(),
      cream,
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - 6 * s, y + 6 * s, x + 6 * s, y + 22 * s),
      Radius.circular(4 * s),
    );
    canvas.drawRRect(body, cream);
    canvas.drawRRect(body.deflate(2.4 * s), Paint()..color = _gold);
    canvas.drawRect(
      Rect.fromLTRB(x - 4 * s, y + 22 * s, x + 4 * s, y + 24 * s),
      cream,
    );
  }

  void _dunes(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 96)
        ..cubicTo(30, 82, 58, 102, _w, 88)
        ..lineTo(_w, _h)
        ..lineTo(0, _h)
        ..close(),
      Paint()..color = _cream.withValues(alpha: 0.55),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 108)
        ..cubicTo(40, 108, 66, 92, _w, 102)
        ..lineTo(_w, _h)
        ..lineTo(0, _h)
        ..close(),
      Paint()..color = _cream.withValues(alpha: 0.85),
    );
  }

  /// Petites étoiles, toujours aux mêmes places.
  void _stars(Canvas canvas, int seed, {int count = 14}) {
    final rnd = math.Random(seed);
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * _w, 14 + rnd.nextDouble() * 70),
        0.6 + rnd.nextDouble() * 0.9,
        Paint()
          ..color = _cream.withValues(alpha: 0.45 + rnd.nextDouble() * 0.45),
      );
    }
  }

  /// Étoile à huit branches.
  static Path star8(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : r * 0.62;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(FlyerArchPainter old) =>
      old.scene != scene || old.colors != colors;
}

/// Vagues du bas de l'annonce, soulignées d'un filet doré.
class FlyerWavesPainter extends CustomPainter {
  const FlyerWavesPainter(this.colors);

  final EventFlyerColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void fill(Path line, double alpha) => canvas.drawPath(
      Path.from(line)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = colors.wave.withValues(alpha: alpha),
    );
    fill(
      Path()
        ..moveTo(0, h * 0.12)
        ..cubicTo(w * 0.18, h * 0.14, w * 0.26, h * 0.98, w * 0.5, h * 0.98)
        ..cubicTo(w * 0.76, h * 0.98, w * 0.82, h * 0.1, w, 0),
      0.24,
    );
    fill(
      Path()
        ..moveTo(0, h)
        ..lineTo(w * 0.42, h)
        ..cubicTo(w * 0.62, h * 0.8, w * 0.76, h * 0.3, w, h * 0.5),
      0.22,
    );
    final gold = Path()
      ..moveTo(0, h * 0.72)
      ..cubicTo(w * 0.2, h * 0.12, w * 0.34, h * 0.98, w * 0.62, h * 0.98);
    fill(Path.from(gold)..lineTo(w, h * 0.98), 0.18);
    canvas.drawPath(
      gold,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          colors: [colors.gold, colors.gold, colors.gold.withValues(alpha: 0)],
          stops: const [0, 0.4, 0.62],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(FlyerWavesPainter old) => old.colors != colors;
}

/// Filet doré terminé par un point, à côté du petit titre.
class FlyerLinePainter extends CustomPainter {
  const FlyerLinePainter(this.color, {this.flip = false});

  final Color color;

  /// Point à gauche plutôt qu'à droite.
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 6) return;
    if (flip) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final y = size.height / 2;
    final r = Rect.fromLTRB(0, y - 0.6, size.width - 2, y + 0.6);
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0), color])
            .createShader(r),
    );
    canvas.drawCircle(Offset(size.width - 2, y), 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(FlyerLinePainter old) =>
      old.color != color || old.flip != flip;
}

/// Petit rameau doré à trois feuilles, de chaque côté du grand titre.
class FlyerLeafPainter extends CustomPainter {
  const FlyerLeafPainter(this.colors, {this.flip = false});

  final EventFlyerColors colors;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    // Le rameau pointe vers l'extérieur, dans les deux sens de lecture.
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeJoin = StrokeJoin.round
      ..color = colors.gold;
    canvas.translate(size.width / 2, size.height / 2);
    if (flip) canvas.scale(-1, 1);
    canvas.translate(size.width / 2 - 1, 0);
    for (final (a, l) in const [
      (math.pi, 17.0),
      (math.pi * 0.66, 11.0),
      (-math.pi * 0.66, 11.0),
    ]) {
      canvas.save();
      canvas.rotate(a);
      canvas.drawPath(
        Path()
          ..moveTo(1, 0)
          ..quadraticBezierTo(l * 0.5, -l * 0.34, l, 0)
          ..quadraticBezierTo(l * 0.5, l * 0.34, 1, 0),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FlyerLeafPainter old) =>
      old.colors != colors || old.flip != flip;
}
