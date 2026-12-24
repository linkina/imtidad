import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/soft_tones.dart';
import 'challenges.dart';

/// Vert des défis terminés : barre, pastille et coche.
const challengeDoneGreen = Color(0xFF2FB344);

/// Dessin du défi, sur des dunes, côté fin de ligne (aucun être vivant).
enum ChallengeArt {
  mosque,
  moon,
  lantern,
  lanterns,
  stars,
  book,
  sunrise,
  star8,
  kaaba,
  arch,
  mountain,
  crescent,
}

ChallengeArt challengeArt(ChallengeId id) => switch (id) {
  ChallengeId.kahf => ChallengeArt.mosque,
  ChallengeId.mulk => ChallengeArt.moon,
  ChallengeId.ramadanKhatma => ChallengeArt.lanterns,
  ChallengeId.laylatQadr => ChallengeArt.stars,
  ChallengeId.hifzWeek || ChallengeId.hifzDay => ChallengeArt.book,
  ChallengeId.adhkarWeek => ChallengeArt.sunrise,
  ChallengeId.salawat => ChallengeArt.lantern,
  ChallengeId.kursi => ChallengeArt.star8,
  ChallengeId.dhulHijja => ChallengeArt.kaaba,
  ChallengeId.sacredTasbih => ChallengeArt.arch,
  ChallengeId.arafa => ChallengeArt.mountain,
  ChallengeId.shawwal || ChallengeId.ashura => ChallengeArt.crescent,
};

const _cream = Color(0xFFFFF6E0);
const _glow = Color(0xFFFFDF9A);

/// Fond d'une carte défi : dégradé doux, lueur, dessin et dunes. Le bas de
/// la carte reste clair pour la barre et le bouton.
class ChallengeArtPainter extends CustomPainter {
  const ChallengeArtPainter(
    this.art,
    this.tone, {
    this.rtl = false,
    this.dark = false,
    this.done = false,
  });

  final ChallengeArt art;
  final SoftTone tone;
  final bool rtl;
  final bool dark;
  final bool done;

  /// Hauteur du paysage ; en dessous, la carte est unie.
  static const _ground = 104.0;

  Color get _ink => dark ? tone.darkAccent : tone.art;

  Paint _fill(double alpha) => Paint()..color = _ink.withValues(alpha: alpha);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.save();
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final start = dark
        ? tone.darkSurface
        : Color.lerp(tone.background, Colors.white, done ? 0.7 : 0.35)!;
    final end = dark
        ? tone.darkBackground
        : done
        ? Color.lerp(tone.background, Colors.white, 0.35)!
        : tone.background;
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, end],
        ).createShader(box),
    );
    // Ciel du soir, plus soutenu du côté du dessin.
    if (art == ChallengeArt.moon || art == ChallengeArt.stars) {
      final sky = Rect.fromLTRB(size.width - 160, 0, size.width, _ground + 16);
      canvas.saveLayer(sky, Paint());
      canvas.drawRect(
        sky,
        Paint()
          ..shader = LinearGradient(
            colors: [
              _ink.withValues(alpha: 0),
              _ink.withValues(alpha: dark ? 0.35 : 0.85),
            ],
          ).createShader(sky),
      );
      canvas.drawRect(
        sky,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
            stops: [0, 0.6, 1],
          ).createShader(sky),
      );
      canvas.restore();
    }
    // Repère du dessin : 100 de large, posé sur les dunes ; un peu décalé
    // une fois le défi terminé, pour laisser la place de la coche.
    const area = Rect.fromLTRB(-20, 0, 120, _ground + 2);
    canvas.save();
    canvas.translate(size.width - (done ? 108 : 100), 0);
    canvas.clipRect(area);
    canvas.saveLayer(area, Paint());
    _scene(canvas);
    // Le pied du dessin se perd dans les dunes.
    canvas.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
          stops: [0, 0.84, 1],
        ).createShader(area),
    );
    canvas.restore();
    canvas.restore();
    _dunes(canvas, size);
    canvas.restore();
  }

  void _dunes(Canvas canvas, Size size) {
    final w = size.width;
    void dune(Path line, double top, double alpha) {
      final r = Rect.fromLTRB(0, top, w, _ground + 26);
      canvas.drawPath(
        line
          ..lineTo(w, r.bottom)
          ..lineTo(0, r.bottom)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _ink.withValues(alpha: alpha),
              _ink.withValues(alpha: 0),
            ],
          ).createShader(r),
      );
    }

    dune(
      Path()
        ..moveTo(0, 84)
        ..cubicTo(w * 0.22, 72, w * 0.38, 102, w * 0.6, 100)
        ..cubicTo(w * 0.76, 99, w * 0.88, 88, w, 92),
      78,
      dark ? 0.22 : 0.26,
    );
    dune(
      Path()
        ..moveTo(0, 104)
        ..cubicTo(w * 0.3, 106, w * 0.6, 92, w * 0.78, 95)
        ..cubicTo(w * 0.88, 97, w * 0.94, 90, w, 86),
      86,
      dark ? 0.26 : 0.34,
    );
  }

  /// Halo de lumière chaude.
  void _light(Canvas canvas, Offset c, double r, [double alpha = 0.9]) {
    final box = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _glow.withValues(alpha: dark ? alpha * 0.55 : alpha),
            _glow.withValues(alpha: 0),
          ],
        ).createShader(box),
    );
  }

  void _scene(Canvas canvas) {
    switch (art) {
      case ChallengeArt.mosque:
        _light(canvas, const Offset(52, 72), 46, 0.75);
        _minaret(canvas, 14, 66);
        _minaret(canvas, 23, 78);
        canvas.drawPath(_dome(56, 96, 27, 38), _domePaint(38, 100));
        _finial(canvas, 56, 37);
        _light(canvas, const Offset(56, 94), 20);
      case ChallengeArt.moon:
        _crescent(canvas, const Offset(50, 42), 23, Paint()..color = _cream);
        _sparkle(canvas, const Offset(82, 24), 4);
        _sparkle(canvas, const Offset(86, 60), 2.4);
        _sparkle(canvas, const Offset(20, 64), 2.4);
      case ChallengeArt.lantern:
        _light(canvas, const Offset(56, 62), 48, 0.8);
        _lantern(canvas, 56, 0, 14, 1);
      case ChallengeArt.lanterns:
        _light(canvas, const Offset(64, 54), 46, 0.7);
        _crescent(canvas, const Offset(28, 30), 11, _fill(0.75));
        _lantern(canvas, 68, 0, 12, 0.82);
        _lantern(canvas, 34, 0, 48, 0.46);
      case ChallengeArt.stars:
        final rnd = math.Random(27);
        for (var i = 0; i < 22; i++) {
          canvas.drawCircle(
            Offset(4 + rnd.nextDouble() * 92, 8 + rnd.nextDouble() * 74),
            0.7 + rnd.nextDouble() * 0.9,
            Paint()..color = _cream.withValues(alpha: 0.9),
          );
        }
        _crescent(canvas, const Offset(58, 40), 15, Paint()..color = _cream);
        _sparkle(canvas, const Offset(84, 26), 5);
        _sparkle(canvas, const Offset(30, 24), 3.4);
        _sparkle(canvas, const Offset(82, 66), 3.4);
      case ChallengeArt.book:
        _light(canvas, const Offset(54, 54), 44, 0.85);
        _book(canvas, const Offset(54, 66));
        _sparkle(canvas, const Offset(54, 28), 5);
        _sparkle(canvas, const Offset(36, 38), 2.6);
        _sparkle(canvas, const Offset(74, 36), 2.6);
      case ChallengeArt.sunrise:
        const c = Offset(54, 94);
        _light(canvas, c, 62);
        final ray = _fill(0.4)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.4;
        for (var k = 1; k < 8; k++) {
          final d = Offset.fromDirection(math.pi + k * math.pi / 8);
          canvas.drawLine(c + d * 38, c + d * (k.isEven ? 52 : 47), ray);
        }
        canvas.drawCircle(
          c,
          29,
          Paint()..color = Color.lerp(_glow, _ink, dark ? 0.35 : 0.15)!,
        );
      case ChallengeArt.star8:
        const c = Offset(56, 50);
        _light(canvas, c, 46, 0.8);
        for (final (r, a) in const [(33.0, 0.35), (24.0, 0.6)]) {
          canvas.drawPath(_star8(c, r), _fill(a));
        }
        canvas.drawPath(_star8(c, 13), Paint()..color = _cream);
      case ChallengeArt.kaaba:
        _light(canvas, const Offset(56, 66), 48, 0.85);
        _kaaba(canvas);
      case ChallengeArt.arch:
        _light(canvas, const Offset(58, 74), 44, 0.8);
        canvas.drawPath(_arch(58, 100, 28, 74), _domePaint(26, 104, 0.6));
        final door = _arch(58, 100, 18, 54);
        canvas.drawPath(
          door,
          Paint()..color = _cream.withValues(alpha: dark ? 0.35 : 0.85),
        );
        canvas.save();
        canvas.clipPath(door);
        _light(canvas, const Offset(58, 92), 34);
        canvas.restore();
        _finial(canvas, 58, 27);
      case ChallengeArt.mountain:
        _light(canvas, const Offset(50, 52), 46, 0.9);
        canvas.drawPath(
          Path()
            ..moveTo(-6, 104)
            ..cubicTo(16, 88, 28, 62, 44, 54)
            ..cubicTo(54, 49, 62, 50, 70, 60)
            ..cubicTo(80, 74, 92, 86, 112, 96)
            ..lineTo(112, 104)
            ..close(),
          _domePaint(50, 104, 0.7),
        );
        // Colonne au sommet du mont.
        canvas.drawPath(
          Path()
            ..moveTo(52.5, 54)
            ..lineTo(54, 38)
            ..lineTo(56, 36)
            ..lineTo(58, 38)
            ..lineTo(59.5, 54)
            ..close(),
          Paint()..color = dark ? _ink : _cream,
        );
      case ChallengeArt.crescent:
        _light(canvas, const Offset(54, 48), 46, 0.8);
        _crescent(canvas, const Offset(52, 48), 25, _fill(0.75));
        _sparkle(canvas, const Offset(66, 40), 6);
        _sparkle(canvas, const Offset(88, 26), 3);
        _sparkle(canvas, const Offset(20, 28), 3);
    }
  }

  Paint _domePaint(double top, double bottom, [double alpha = 0.85]) =>
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _ink.withValues(alpha: alpha),
            _ink.withValues(alpha: alpha * 0.45),
          ],
        ).createShader(Rect.fromLTRB(0, top, 100, bottom));

  /// Coupole de demi-largeur [r], de la pointe [top] au sol [base].
  Path _dome(double x, double base, double r, double top) {
    final mid = top + (base - top) * 0.62;
    return Path()
      ..moveTo(x - r, base + 4)
      ..lineTo(x - r, mid)
      ..cubicTo(x - r, top + 14, x - 7, top + 13, x, top)
      ..cubicTo(x + 7, top + 13, x + r, top + 14, x + r, mid)
      ..lineTo(x + r, base + 4)
      ..close();
  }

  Path _arch(double x, double base, double r, double h) {
    final top = base - h;
    return Path()
      ..moveTo(x - r, base + 4)
      ..lineTo(x - r, top + r * 1.1)
      ..cubicTo(x - r, top + r * 0.45, x - r * 0.4, top + r * 0.35, x, top)
      ..cubicTo(
        x + r * 0.4,
        top + r * 0.35,
        x + r,
        top + r * 0.45,
        x + r,
        top + r * 1.1,
      )
      ..lineTo(x + r, base + 4)
      ..close();
  }

  /// Flèche et petit croissant au sommet, dont le pied est à [y].
  void _finial(Canvas canvas, double x, double y) {
    canvas.drawRect(Rect.fromLTRB(x - 0.7, y - 7, x + 0.7, y + 3), _fill(0.9));
    canvas.drawCircle(Offset(x, y - 2), 1.8, _fill(0.9));
    _crescent(canvas, Offset(x, y - 13), 6, _fill(0.9));
  }

  void _minaret(Canvas canvas, double x, double top) {
    canvas.drawRect(Rect.fromLTRB(x - 2.4, top, x + 2.4, 102), _fill(0.4));
    canvas.drawPath(
      Path()
        ..moveTo(x - 3.4, top)
        ..lineTo(x, top - 9)
        ..lineTo(x + 3.4, top)
        ..close(),
      _fill(0.4),
    );
  }

  /// Lanterne suspendue de l'échelle [s], dont l'anneau est à [top].
  void _lantern(Canvas canvas, double x, double from, double top, double s) {
    final metal = Paint()..color = _ink.withValues(alpha: 0.95);
    final line = Paint()
      ..color = _ink.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(x, from), Offset(x, top), line);
    canvas.save();
    canvas.translate(x, top);
    canvas.scale(s);
    canvas.drawCircle(const Offset(0, 3), 3, line);
    canvas.drawPath(
      Path()
        ..moveTo(-15, 25)
        ..cubicTo(-14, 14, -4, 15, 0, 6)
        ..cubicTo(4, 15, 14, 14, 15, 25)
        ..close(),
      metal,
    );
    final glass = Path()
      ..moveTo(-15, 28)
      ..lineTo(15, 28)
      ..lineTo(12, 68)
      ..lineTo(-12, 68)
      ..close();
    canvas.drawPath(glass, Paint()..color = const Color(0xFFFFF1CC));
    canvas.save();
    canvas.clipPath(glass);
    canvas.drawCircle(
      const Offset(0, 54),
      24,
      Paint()
        ..shader =
            RadialGradient(
              colors: [const Color(0xFFFFB84D), _glow.withValues(alpha: 0)],
            ).createShader(
              Rect.fromCircle(center: const Offset(0, 54), radius: 24),
            ),
    );
    canvas.restore();
    final bar = Paint()
      ..color = metal.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(glass, bar);
    canvas.drawLine(const Offset(-5, 28), const Offset(-4, 68), bar);
    canvas.drawLine(const Offset(5, 28), const Offset(4, 68), bar);
    for (final r in const [
      Rect.fromLTRB(-18, 24, 18, 29),
      Rect.fromLTRB(-15, 67, 15, 71),
      Rect.fromLTRB(-18, 71, 18, 75),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        metal,
      );
    }
    canvas.restore();
  }

  void _book(Canvas canvas, Offset c) {
    for (final d in const [-1.0, 1.0]) {
      Path page(double grow) => Path()
        ..moveTo(c.dx, c.dy - 14)
        ..quadraticBezierTo(
          c.dx + d * 16,
          c.dy - 24,
          c.dx + d * (34 + grow),
          c.dy - 17,
        )
        ..lineTo(c.dx + d * (34 + grow), c.dy + 13 + grow)
        ..quadraticBezierTo(
          c.dx + d * 16,
          c.dy + 6 + grow,
          c.dx,
          c.dy + 16 + grow,
        )
        ..close();
      canvas.drawPath(page(3), _fill(0.85));
      canvas.drawPath(page(0), Paint()..color = _cream);
      final line = _fill(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (var k = 0; k < 3; k++) {
        final y = c.dy - 9 + k * 7;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + d * 6, y)
            ..quadraticBezierTo(c.dx + d * 17, y - 7, c.dx + d * 28, y - 4),
          line,
        );
      }
    }
    canvas.drawLine(
      c + const Offset(0, -14),
      c + const Offset(0, 17),
      _fill(0.7)..strokeWidth = 1.4,
    );
  }

  void _kaaba(Canvas canvas) {
    // Vue du sol : l'angle proche est le plus haut.
    final front = Path()
      ..moveTo(28, 50)
      ..lineTo(64, 43)
      ..lineTo(64, 104)
      ..lineTo(28, 104)
      ..close();
    final side = Path()
      ..moveTo(64, 43)
      ..lineTo(88, 51)
      ..lineTo(88, 104)
      ..lineTo(64, 104)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF4A4038));
    canvas.drawPath(side, Paint()..color = const Color(0xFF332C27));
    final gold = Paint()..color = const Color(0xFFE2B867);
    canvas.drawPath(
      Path()
        ..moveTo(28, 61)
        ..lineTo(64, 55)
        ..lineTo(88, 62)
        ..lineTo(88, 67)
        ..lineTo(64, 60.5)
        ..lineTo(28, 66)
        ..close(),
      gold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(47, 76)
        ..lineTo(56, 75)
        ..lineTo(56, 104)
        ..lineTo(47, 104)
        ..close(),
      gold,
    );
  }

  void _crescent(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        Path()..addOval(
          Rect.fromCircle(
            center: c + Offset(r * 0.46, -r * 0.24),
            radius: r * 0.86,
          ),
        ),
      ),
      paint,
    );
  }

  /// Étoile fine à quatre branches.
  void _sparkle(Canvas canvas, Offset c, double r) {
    final p = Path()..moveTo(c.dx, c.dy - r);
    for (var i = 1; i <= 4; i++) {
      final a = -math.pi / 2 + i * math.pi / 2;
      final tip = c + Offset.fromDirection(a, r);
      p.quadraticBezierTo(c.dx, c.dy, tip.dx, tip.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = _cream);
  }

  Path _star8(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final pt =
          c +
          Offset.fromDirection(
            -math.pi / 2 + i * math.pi / 8,
            i.isEven ? r : r * 0.76,
          );
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(ChallengeArtPainter old) =>
      old.art != art ||
      old.tone != tone ||
      old.rtl != rtl ||
      old.dark != dark ||
      old.done != done;
}

/// Petit chapelet du bouton des défis tasbih.
class BeadsPainter extends CustomPainter {
  const BeadsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(s * 0.54, s * 0.42);
    final paint = Paint()..color = color;
    for (var i = 0; i < 11; i++) {
      canvas.drawCircle(
        c +
            Offset.fromDirection(
              math.pi * 0.72 + i * math.pi * 2 / 11,
              s * .34,
            ),
        s * 0.08,
        paint,
      );
    }
    canvas.drawCircle(Offset(s * 0.24, s * 0.82), s * 0.07, paint);
    canvas.drawCircle(Offset(s * 0.14, s * 0.95), s * 0.05, paint);
  }

  @override
  bool shouldRepaint(BeadsPainter old) => old.color != color;
}
