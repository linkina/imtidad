import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'challenges.dart';

/// Fond doux de la carte d'un défi, selon sa section (peu saturé, pour que
/// le texte blanc reste lisible).
List<Color> challengeColors(ChallengeId id) {
  if (id.qadr) return const [Color(0xFF34407A), Color(0xFF1E2550)];
  if (id.ramadan) return const [Color(0xFF2F5E73), Color(0xFF1D3F50)];
  return switch (id.tab) {
    ChallengeTab.wird => const [Color(0xFF3A6E7A), Color(0xFF26505A)],
    ChallengeTab.hifz => const [Color(0xFF5A5C9E), Color(0xFF3E4078)],
    ChallengeTab.adhkar => const [Color(0xFF7A5A96), Color(0xFF573F70)],
    ChallengeTab.siyam => const [Color(0xFFA2694A), Color(0xFF7A4B33)],
  };
}

/// Vert des défis terminés.
const challengeDoneGreen = Color(0xFF3DD68C);

/// Illustration du défi, dessinée en blanc translucide (aucun être vivant).
enum ChallengeArt {
  cave,
  moon,
  lantern,
  stars,
  book,
  sunrise,
  dome,
  star8,
  cube,
}

ChallengeArt challengeArt(ChallengeId id) => switch (id) {
  ChallengeId.kahf => ChallengeArt.cave,
  ChallengeId.mulk => ChallengeArt.moon,
  ChallengeId.ramadanKhatma => ChallengeArt.lantern,
  ChallengeId.laylatQadr => ChallengeArt.stars,
  ChallengeId.hifzWeek || ChallengeId.hifzDay => ChallengeArt.book,
  ChallengeId.adhkarWeek => ChallengeArt.sunrise,
  ChallengeId.salawat => ChallengeArt.dome,
  ChallengeId.kursi => ChallengeArt.star8,
  ChallengeId.dhulHijja => ChallengeArt.cube,
  ChallengeId.sacredTasbih => ChallengeArt.moon,
  ChallengeId.shawwal ||
  ChallengeId.arafa ||
  ChallengeId.ashura => ChallengeArt.moon,
};

/// Dessine l'illustration dans le coin de la carte (côté fin de ligne).
class ChallengeArtPainter extends CustomPainter {
  const ChallengeArtPainter(this.art, {this.rtl = false});

  final ChallengeArt art;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.14);
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // Zone de dessin : un carré dans le coin haut, côté fin de ligne.
    final s = size.height * 0.9;
    final left = rtl ? 0.0 : size.width - s;
    canvas.save();
    canvas.translate(left, 0);
    switch (art) {
      case ChallengeArt.cave:
        final arch = Path()
          ..moveTo(s * 0.15, s)
          ..lineTo(s * 0.15, s * 0.55)
          ..arcToPoint(
            Offset(s * 0.85, s * 0.55),
            radius: Radius.circular(s * 0.35),
          )
          ..lineTo(s * 0.85, s)
          ..close();
        canvas.drawPath(arch, fill);
        _star(canvas, Offset(s * 0.5, s * 0.12), s * 0.06, fill);
      case ChallengeArt.moon:
        _crescent(canvas, Offset(s * 0.55, s * 0.4), s * 0.28, fill);
        _star(canvas, Offset(s * 0.18, s * 0.2), s * 0.05, fill);
        _star(canvas, Offset(s * 0.85, s * 0.8), s * 0.04, fill);
        canvas.drawLine(Offset(0, s * 0.92), Offset(s, s * 0.92), line);
      case ChallengeArt.lantern:
        _lantern(canvas, Offset(s * 0.42, 0), s * 0.95, fill, line);
        _crescent(canvas, Offset(s * 0.82, s * 0.25), s * 0.12, fill);
      case ChallengeArt.stars:
        final rnd = math.Random(27);
        for (var i = 0; i < 14; i++) {
          _star(
            canvas,
            Offset(rnd.nextDouble() * s, rnd.nextDouble() * s * 0.9),
            s * (0.025 + rnd.nextDouble() * 0.035),
            fill,
          );
        }
        _crescent(canvas, Offset(s * 0.62, s * 0.32), s * 0.16, fill);
      case ChallengeArt.book:
        final c = Offset(s * 0.5, s * 0.6);
        for (final dir in [-1.0, 1.0]) {
          final page = Path()
            ..moveTo(c.dx, c.dy - s * 0.25)
            ..quadraticBezierTo(
              c.dx + dir * s * 0.2,
              c.dy - s * 0.33,
              c.dx + dir * s * 0.42,
              c.dy - s * 0.25,
            )
            ..lineTo(c.dx + dir * s * 0.42, c.dy + s * 0.2)
            ..quadraticBezierTo(
              c.dx + dir * s * 0.2,
              c.dy + s * 0.12,
              c.dx,
              c.dy + s * 0.2,
            )
            ..close();
          canvas.drawPath(page, fill);
          for (var k = 0; k < 3; k++) {
            final y = c.dy - s * 0.12 + k * s * 0.1;
            canvas.drawLine(
              Offset(c.dx + dir * s * 0.08, y),
              Offset(c.dx + dir * s * 0.34, y),
              line,
            );
          }
        }
      case ChallengeArt.sunrise:
        final c = Offset(s * 0.5, s * 0.8);
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: s * 0.24),
          math.pi,
          math.pi,
          true,
          fill,
        );
        for (var k = 0; k <= 6; k++) {
          final a = math.pi + k * math.pi / 6;
          canvas.drawLine(
            c + Offset(math.cos(a), math.sin(a)) * s * 0.32,
            c + Offset(math.cos(a), math.sin(a)) * s * 0.44,
            line,
          );
        }
        canvas.drawLine(Offset(0, c.dy), Offset(s, c.dy), line);
      case ChallengeArt.dome:
        final base = s * 0.95;
        canvas.drawRect(Rect.fromLTRB(s * 0.25, s * 0.6, s * 0.75, base), fill);
        canvas.drawArc(
          Rect.fromCircle(center: Offset(s * 0.5, s * 0.6), radius: s * 0.25),
          math.pi,
          math.pi,
          true,
          fill,
        );
        canvas.drawRect(
          Rect.fromLTRB(s * 0.82, s * 0.25, s * 0.92, base),
          fill,
        );
        _crescent(canvas, Offset(s * 0.5, s * 0.25), s * 0.06, fill);
      case ChallengeArt.star8:
        final c = Offset(s * 0.5, s * 0.45);
        final r = s * 0.3;
        for (final turn in [0.0, math.pi / 4]) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(turn);
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * 1.5,
              height: r * 1.5,
            ),
            fill,
          );
          canvas.restore();
        }
        canvas.drawCircle(c, r * 0.35, line);
      case ChallengeArt.cube:
        final p = Path()
          ..moveTo(s * 0.5, s * 0.2)
          ..lineTo(s * 0.85, s * 0.35)
          ..lineTo(s * 0.85, s * 0.8)
          ..lineTo(s * 0.5, s * 0.95)
          ..lineTo(s * 0.15, s * 0.8)
          ..lineTo(s * 0.15, s * 0.35)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawLine(
          Offset(s * 0.15, s * 0.45),
          Offset(s * 0.5, s * 0.6),
          line,
        );
        canvas.drawLine(
          Offset(s * 0.5, s * 0.6),
          Offset(s * 0.85, s * 0.45),
          line,
        );
    }
    canvas.restore();
  }

  void _crescent(Canvas canvas, Offset c, double r, Paint paint) {
    final moon = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final cut = Path()
      ..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.45, -r * 0.2),
          radius: r * 0.85,
        ),
      );
    canvas.drawPath(Path.combine(PathOperation.difference, moon, cut), paint);
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p..close(), paint);
  }

  void _lantern(Canvas canvas, Offset top, double h, Paint fill, Paint line) {
    final w = h * 0.45;
    final x = top.dx;
    canvas.drawLine(top, Offset(x, h * 0.18), line);
    final cap = Path()
      ..moveTo(x - w * 0.25, h * 0.3)
      ..lineTo(x, h * 0.18)
      ..lineTo(x + w * 0.25, h * 0.3)
      ..close();
    canvas.drawPath(cap, fill);
    final body = Path()
      ..moveTo(x - w * 0.3, h * 0.32)
      ..lineTo(x + w * 0.3, h * 0.32)
      ..lineTo(x + w * 0.5, h * 0.6)
      ..lineTo(x + w * 0.3, h * 0.9)
      ..lineTo(x - w * 0.3, h * 0.9)
      ..lineTo(x - w * 0.5, h * 0.6)
      ..close();
    canvas.drawPath(body, fill);
    canvas.drawLine(Offset(x, h * 0.32), Offset(x, h * 0.9), line);
    canvas.drawLine(
      Offset(x - w * 0.5, h * 0.6),
      Offset(x + w * 0.5, h * 0.6),
      line,
    );
  }

  @override
  bool shouldRepaint(ChallengeArtPainter old) =>
      old.art != art || old.rtl != rtl;
}
