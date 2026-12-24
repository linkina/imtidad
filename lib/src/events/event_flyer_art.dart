import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'event_flyer.dart' show EventFlyerColors;

/// Dessin en haut d'une annonce (jamais d'être vivant).
enum EventScene {
  /// Mosquée et croissant (vendredi, Aïd al-Fitr).
  mosque,

  /// Livre ouvert sur son support et lanterne (jours blancs).
  book,

  /// Lanternes suspendues devant des coupoles (Ramadan).
  lanterns,

  /// Palmier, dunes et croissant (mois sacrés).
  palms,

  /// Nuit étoilée entre deux lanternes (dix dernières nuits).
  nightLanterns,

  /// La Kaaba entre des arcades (Dhou al-Hijja, Aïd al-Adha).
  kaaba,

  /// Le mont Arafa et sa colonne.
  mountain,

  /// Croissant au-dessus de la mer (Achoura).
  sea,

  /// Mosquée et étoiles suspendues (Chawwal, défis de la console).
  hangingStars,
}

const _cream = Color(0xFFFFF8EC);
const _lampGold = Color(0xFFC98B34);
const _lampDark = Color(0xFF9A6322);
const _lampGlow = Color(0xFFFFE08A);

/// Arche, collines de chaque côté et dessin de l'événement, fondus vers le
/// bas dans l'annonce.
class FlyerArchPainter extends CustomPainter {
  const FlyerArchPainter(this.scene, this.colors);

  final EventScene scene;
  final EventFlyerColors colors;

  /// Demi-largeur de l'arche, haut et bas.
  static const _a = 70.0;
  static const _top = 14.0;
  static const _bottom = 134.0;

  Color get _art => colors.arch.first;
  Color get _deep => Color.lerp(_art, colors.button.last, 0.55)!;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Origine en haut, au milieu.
    canvas.translate(size.width / 2, 0);
    final w = size.width / 2;
    _hills(canvas, w);
    _faded(canvas, w, 0.62, () => _arch(canvas));
    _faded(canvas, w, 0.84, () => _scene(canvas));
    canvas.restore();
  }

  /// Dessine [draw], fondu dans la brume à partir de [from] de la hauteur.
  void _faded(Canvas canvas, double w, double from, VoidCallback draw) {
    final box = Rect.fromLTRB(-w, 0, w, _bottom);
    canvas.saveLayer(box, Paint());
    draw();
    canvas.drawRect(
      box,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Colors.white, Color(0x00FFFFFF)],
          stops: [0, from, 0.98],
        ).createShader(box),
    );
    canvas.restore();
  }

  void _hills(Canvas canvas, double w) {
    void hill(double x0, double peak, double x1, double y, double alpha) {
      final rect = Rect.fromLTRB(-w, y, w, 142);
      canvas.drawPath(
        Path()
          ..moveTo(x0, 142)
          ..lineTo(x0, y + 22)
          ..cubicTo((x0 + peak) / 2, y + 8, (x0 + peak) / 2, y, peak, y)
          ..cubicTo((peak + x1) / 2, y, (peak + x1) / 2, y + 34, x1, y + 44)
          ..lineTo(x1, 142)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.wave.withValues(alpha: alpha),
              colors.wave.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }

    hill(-w, -w * 0.62, 30, 82, 0.38);
    hill(w, w * 0.66, -30, 78, 0.34);
  }

  void _arch(Canvas canvas) {
    const box = Rect.fromLTRB(-_a, _top, _a, _bottom);
    final arch = Path()
      ..moveTo(-_a, _bottom)
      ..lineTo(-_a, 76)
      ..cubicTo(-_a, 46, -20, 42, 0, _top)
      ..cubicTo(20, 42, _a, 46, _a, 76)
      ..lineTo(_a, _bottom)
      ..close();
    canvas.drawPath(
      arch,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.arch,
          stops: const [0.15, 0.62, 1],
        ).createShader(box),
    );
  }

  void _scene(Canvas canvas) {
    switch (scene) {
      case EventScene.mosque:
        _mosque(canvas, _cream);
        _crescent(canvas, const Offset(0, 53), 12);
      case EventScene.hangingStars:
        _mosque(canvas, _cream);
        for (final (x, y, r) in const [
          (-46.0, 72.0, 6.5),
          (-24.0, 56.0, 5.0),
          (0.0, 48.0, 7.0),
          (24.0, 56.0, 5.0),
          (46.0, 72.0, 6.5),
        ]) {
          _thread(canvas, x, _archTop(x), y - r, _cream);
          canvas.drawPath(_star8(Offset(x, y), r), Paint()..color = _cream);
        }
      case EventScene.book:
        _stars(canvas, 4, 9);
        _glow(canvas, const Offset(0, 98), 46);
        _bookStand(canvas, const Offset(-6, 102));
        _lantern(canvas, 66, 62, 1.35, hang: false);
      case EventScene.lanterns:
        _glow(canvas, const Offset(0, 104), 50);
        canvas.save();
        canvas.translate(12, 0);
        _mosque(canvas, _deep.withValues(alpha: 0.75), minarets: false);
        canvas.restore();
        _lantern(canvas, -66, 62, 1.3);
        _lantern(canvas, 14, 30, 0.85);
        _lantern(canvas, 45, 54, 0.75);
      case EventScene.palms:
        _crescent(canvas, const Offset(20, 60), 14);
        _dune(canvas, const [-130, 122, -70, 108, 0, 122, 60, 128], 0.45);
        _dune(canvas, const [-10, 126, 50, 106, 74, 82, 150, 122], 0.8);
        _palm(canvas, const Offset(-96, 116));
      case EventScene.nightLanterns:
        _stars(canvas, 6, 16);
        _crescent(canvas, const Offset(18, 62), 16);
        _dune(canvas, const [-70, 112, -30, 92, 10, 108, 70, 104], 0.25);
        _lantern(canvas, -98, 56, 1.15);
        _lantern(canvas, 98, 56, 1.15);
      case EventScene.kaaba:
        _arcade(canvas, -50);
        _arcade(canvas, 50);
        _kaaba(canvas);
      case EventScene.mountain:
        _glow(canvas, const Offset(0, 78), 44);
        _arafa(canvas);
      case EventScene.sea:
        _stars(canvas, 9, 10);
        _glow(canvas, const Offset(0, 66), 34);
        _crescent(canvas, const Offset(0, 66), 17);
        _sea(canvas);
    }
  }

  /// Bord de l'arche au-dessus de [x], pour y accrocher un fil.
  double _archTop(double x) => _top + 40 * math.pow(x.abs() / 50, 0.7);

  void _thread(Canvas canvas, double x, double y0, double y1, Color c) =>
      canvas.drawLine(
        Offset(x, y0),
        Offset(x, y1),
        Paint()
          ..color = c.withValues(alpha: 0.7)
          ..strokeWidth = 0.9,
      );

  void _glow(Canvas canvas, Offset c, double r) {
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xB3FFF1D0), Color(0x00FFF1D0)],
        ).createShader(rect),
    );
  }

  void _crescent(Canvas canvas, Offset c, double r) => canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.42, -r * 0.24),
          radius: r * 0.86,
        ),
      ),
    ),
    Paint()..color = _cream,
  );

  Path _dome(double cx, double base, double r, double h) => Path()
    ..moveTo(cx - r * 0.86, base)
    ..cubicTo(
      cx - r * 1.3,
      base - h * 0.5,
      cx - r * 0.5,
      base - h * 0.72,
      cx,
      base - h,
    )
    ..cubicTo(
      cx + r * 0.5,
      base - h * 0.72,
      cx + r * 1.3,
      base - h * 0.5,
      cx + r * 0.86,
      base,
    )
    ..close();

  void _mosque(Canvas canvas, Color color, {bool minarets = true}) {
    final p = Paint()..color = color;
    canvas.drawPath(_dome(0, 116, 27, 38), p);
    canvas.drawRect(const Rect.fromLTRB(-0.8, 69, 0.8, 80), p);
    canvas.drawCircle(const Offset(0, 74), 1.9, p);
    canvas.drawRect(const Rect.fromLTRB(-36, 117, 36, _bottom), p);
    for (final x in const [-33.0, 33.0]) {
      canvas.drawPath(_dome(x, 117, 6, 11), p);
    }
    if (!minarets) return;
    for (final x in const [-52.0, 52.0]) {
      canvas.drawRect(Rect.fromLTRB(x - 3.6, 88, x + 3.6, _bottom), p);
      canvas.drawRect(Rect.fromLTRB(x - 5.4, 95, x + 5.4, 97.5), p);
      canvas.drawPath(_dome(x, 88, 4.4, 10), p);
      canvas.drawRect(Rect.fromLTRB(x - 0.6, 72, x + 0.6, 80), p);
    }
  }

  /// Lanterne dorée, suspendue au haut de l'annonce ou posée.
  void _lantern(
    Canvas canvas,
    double x,
    double y,
    double s, {
    bool hang = true,
  }) {
    if (hang) _thread(canvas, x, 0, y, _lampGold);
    _glow(canvas, Offset(x, y + 24 * s), 26 * s);
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(s);
    final gold = Paint()..color = _lampGold;
    final dark = Paint()..color = _lampDark;
    canvas.drawCircle(
      const Offset(0, 2.6),
      2.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = _lampDark,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-8, 14)
        ..cubicTo(-7, 8, -2, 8, 0, 4.5)
        ..cubicTo(2, 8, 7, 8, 8, 14)
        ..close(),
      gold,
    );
    canvas.drawRect(const Rect.fromLTRB(-9.5, 13.5, 9.5, 16), dark);
    final body = Path()
      ..moveTo(-8, 16)
      ..lineTo(8, 16)
      ..lineTo(6.4, 34)
      ..lineTo(-6.4, 34)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF6CF), _lampGlow, Color(0xFFF0B24A)],
        ).createShader(const Rect.fromLTRB(-10, 14, 10, 38)),
    );
    final bar = Paint()
      ..color = _lampDark
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(body, bar);
    canvas.drawLine(const Offset(-2.7, 16), const Offset(-2.2, 34), bar);
    canvas.drawLine(const Offset(2.7, 16), const Offset(2.2, 34), bar);
    canvas.drawRect(const Rect.fromLTRB(-8, 33.5, 8, 36), dark);
    canvas.drawPath(
      Path()
        ..moveTo(-6, 36)
        ..lineTo(6, 36)
        ..lineTo(hang ? 1 : 7.5, 40)
        ..lineTo(hang ? -1 : -7.5, 40)
        ..close(),
      gold,
    );
    canvas.restore();
  }

  /// Livre ouvert sur un support en bois ; les pages restent sans texte.
  void _bookStand(Canvas canvas, Offset c) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    final wood = Paint()
      ..color = const Color(0xFF8A5A3A)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-22, 2), const Offset(20, 21), wood);
    canvas.drawLine(
      const Offset(22, 2),
      const Offset(-20, 21),
      wood..color = const Color(0xFFA06C46),
    );
    for (final k in const [-1.0, 1.0]) {
      final cover = Path()
        ..moveTo(0, 10)
        ..lineTo(k * 37, -8)
        ..lineTo(k * 33, -21)
        ..lineTo(0, -4)
        ..close();
      canvas.drawPath(cover, Paint()..color = const Color(0xFFB98A55));
      final page = Path()
        ..moveTo(0, 7)
        ..cubicTo(k * 10, -4, k * 24, -5, k * 34, -10)
        ..lineTo(k * 29, -25)
        ..cubicTo(k * 20, -22, k * 8, -20, 0, -10)
        ..close();
      canvas.drawPath(
        page,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment(-k, 0),
                end: Alignment(k, 0),
                colors: const [Color(0xFFEAD9B8), Color(0xFFFFFAEC)],
              ).createShader(
                Rect.fromLTRB(math.min(0, k * 34), -25, math.max(0, k * 34), 7),
              ),
      );
    }
    canvas.restore();
  }

  void _dune(Canvas canvas, List<double> v, double alpha) => canvas.drawPath(
    Path()
      ..moveTo(v[0], v[1])
      ..quadraticBezierTo((v[0] + v[2]) / 2, v[3], v[2], v[3])
      ..quadraticBezierTo((v[2] + v[4]) / 2, v[3], v[4], v[5])
      ..quadraticBezierTo((v[4] + v[6]) / 2, v[7], v[6], v[7])
      ..lineTo(v[6], _bottom)
      ..lineTo(v[0], _bottom)
      ..close(),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _deep.withValues(alpha: alpha),
          _art.withValues(alpha: alpha * 0.2),
        ],
      ).createShader(Rect.fromLTRB(v[0], 80, v[6], _bottom)),
  );

  void _palm(Canvas canvas, Offset foot) {
    final p = Paint()..color = _deep;
    final head = foot + const Offset(3, -40);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - 4, foot.dy)
        ..quadraticBezierTo(foot.dx - 2, foot.dy - 22, head.dx - 2, head.dy)
        ..lineTo(head.dx + 2, head.dy)
        ..quadraticBezierTo(foot.dx + 3, foot.dy - 20, foot.dx + 4, foot.dy)
        ..close(),
      p,
    );
    for (final (dx, dy, up) in const [
      (-30.0, 12.0, -16.0),
      (-27.0, -4.0, -20.0),
      (-12.0, -17.0, -18.0),
      (13.0, -17.0, -18.0),
      (28.0, -4.0, -20.0),
      (30.0, 13.0, -16.0),
      (-14.0, 20.0, -4.0),
      (15.0, 20.0, -4.0),
    ]) {
      final tip = head + Offset(dx, dy);
      canvas.drawPath(
        Path()
          ..moveTo(head.dx, head.dy)
          ..quadraticBezierTo(head.dx + dx * 0.5, head.dy + up, tip.dx, tip.dy)
          ..quadraticBezierTo(
            head.dx + dx * 0.5,
            head.dy + up + 11,
            head.dx,
            head.dy + 3,
          )
          ..close(),
        p,
      );
    }
  }

  void _arcade(Canvas canvas, double x) {
    canvas.drawPath(
      Path()
        ..moveTo(x - 14, _bottom)
        ..lineTo(x - 14, 82)
        ..quadraticBezierTo(x - 12, 70, x, 62)
        ..quadraticBezierTo(x + 12, 70, x + 14, 82)
        ..lineTo(x + 14, _bottom)
        ..close(),
      Paint()..color = _cream.withValues(alpha: 0.6),
    );
    final p = Paint()..color = _art.withValues(alpha: 0.65);
    canvas.drawRect(Rect.fromLTRB(x - 4, 96, x + 4, _bottom), p);
    canvas.drawPath(_dome(x, 96, 5, 11), p);
  }

  void _kaaba(Canvas canvas) {
    // Trois quarts : grande face à gauche, petite face à droite.
    Path face(
      double x0,
      double x1,
      double y0,
      double y1,
      double b0,
      double b1,
    ) => Path()
      ..moveTo(x0, y0)
      ..lineTo(x1, y1)
      ..lineTo(x1, b1)
      ..lineTo(x0, b0)
      ..close();
    canvas.drawPath(
      face(-30, 12, 66, 62, 120, 124),
      Paint()..color = const Color(0xFF2A2B33),
    );
    canvas.drawPath(
      face(12, 30, 62, 67, 124, 120),
      Paint()..color = const Color(0xFF1B1C23),
    );
    final gold = Paint()..color = const Color(0xFFDFA748);
    canvas.drawPath(face(-30, 12, 78, 75, 84, 82), gold);
    canvas.drawPath(
      face(12, 30, 75, 78.5, 82, 84.5),
      Paint()..color = const Color(0xFFB98432),
    );
    canvas.drawPath(face(-4, 6, 95, 94.5, 122, 123), gold);
  }

  void _arafa(Canvas canvas) {
    final hill = Path()
      ..moveTo(-104, _bottom)
      ..cubicTo(-70, 112, -44, 84, -10, 76)
      ..lineTo(10, 76)
      ..cubicTo(44, 84, 70, 112, 104, _bottom)
      ..close();
    final stone = Color.lerp(_art, const Color(0xFF7C8DA6), 0.6)!;
    canvas.drawPath(
      hill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [stone, Color.lerp(stone, Colors.white, 0.5)!],
        ).createShader(const Rect.fromLTRB(-104, 76, 104, _bottom)),
    );
    // Rochers, toujours aux mêmes places.
    canvas.save();
    canvas.clipPath(hill);
    final rnd = math.Random(12);
    for (var i = 0; i < 90; i++) {
      final c = Offset(
        -95 + rnd.nextDouble() * 190,
        79 + rnd.nextDouble() * 52,
      );
      final r = 2.5 + rnd.nextDouble() * 4.5;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - r, c.dy + r * 0.6)
          ..lineTo(c.dx - r * 0.4, c.dy - r * 0.6)
          ..lineTo(c.dx + r * 0.5, c.dy - r * 0.5)
          ..lineTo(c.dx + r, c.dy + r * 0.6)
          ..close(),
        Paint()
          ..color = (rnd.nextBool() ? Colors.white : const Color(0xFF55698A))
              .withValues(alpha: 0.14 + rnd.nextDouble() * 0.2),
      );
    }
    canvas.restore();
    canvas.drawRect(
      const Rect.fromLTRB(-4, 50, 1, 78),
      Paint()..color = const Color(0xFFF6F8FB),
    );
    canvas.drawRect(
      const Rect.fromLTRB(1, 50, 4, 78),
      Paint()..color = const Color(0xFFBCCADB),
    );
  }

  void _sea(Canvas canvas) {
    for (final (y, alpha, shift) in const [
      (98.0, 0.35, 0.0),
      (108.0, 0.5, 14.0),
      (118.0, 0.65, 4.0),
    ]) {
      final path = Path()..moveTo(-120, y);
      for (var x = -120.0; x < 120; x += 30) {
        path.relativeQuadraticBezierTo(7.5, -6 + shift / 7, 15, 0);
        path.relativeQuadraticBezierTo(7.5, 6 - shift / 7, 15, 0);
      }
      path
        ..lineTo(120, _bottom)
        ..lineTo(-120, _bottom)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            colors: [
              _deep.withValues(alpha: 0),
              _deep.withValues(alpha: alpha),
              _deep.withValues(alpha: 0),
            ],
          ).createShader(const Rect.fromLTRB(-120, 90, 120, _bottom)),
      );
    }
  }

  /// Petites étoiles dans l'arche, toujours aux mêmes places.
  void _stars(Canvas canvas, int seed, int count) {
    final rnd = math.Random(seed);
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(-52 + rnd.nextDouble() * 104, 54 + rnd.nextDouble() * 46),
        0.7 + rnd.nextDouble() * 0.9,
        Paint()
          ..color = _cream.withValues(alpha: 0.5 + rnd.nextDouble() * 0.45),
      );
    }
  }

  /// Étoile à huit branches.
  static Path _star8(Offset c, double r) {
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

/// Vagues du bas de l'annonce.
class FlyerWavesPainter extends CustomPainter {
  const FlyerWavesPainter(this.colors);

  final EventFlyerColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void fill(Path line, double alpha) => canvas.drawPath(
      line
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = colors.wave.withValues(alpha: alpha),
    );
    fill(
      Path()
        ..moveTo(0, h * 0.3)
        ..cubicTo(w * 0.2, h * 0.3, w * 0.3, h * 0.95, w * 0.55, h * 0.9)
        ..cubicTo(w * 0.78, h * 0.85, w * 0.84, h * 0.2, w, h * 0.15),
      0.18,
    );
    fill(
      Path()
        ..moveTo(0, h * 0.75)
        ..cubicTo(w * 0.2, h * 0.4, w * 0.36, h * 0.95, w * 0.6, h * 0.8)
        ..cubicTo(w * 0.78, h * 0.68, w * 0.86, h * 0.5, w, h * 0.6),
      0.2,
    );
  }

  @override
  bool shouldRepaint(FlyerWavesPainter old) => old.colors != colors;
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
