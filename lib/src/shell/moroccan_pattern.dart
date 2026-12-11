import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Motifs du bandeau du haut, inspirés des mosquées marocaines et dessinés
/// pour l'app (aucune image extérieure).
enum BannerPattern { stars, zellige, arches }

class MoroccanBanner extends StatelessWidget {
  const MoroccanBanner({super.key, this.pattern = BannerPattern.zellige});

  final BannerPattern pattern;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _BannerPainter(pattern, Theme.of(context).brightness),
    ),
  );
}

class _BannerPainter extends CustomPainter {
  _BannerPainter(this.pattern, this.brightness);

  final BannerPattern pattern;
  final Brightness brightness;

  bool get _dark => brightness == Brightness.dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    switch (pattern) {
      case BannerPattern.stars:
        _stars(canvas, size, _dark ? 0.16 : 0.22);
      case BannerPattern.zellige:
        const band = 12.0;
        _stars(canvas, Size(size.width, size.height - band), 0.07);
        _frieze(canvas, size, band);
      case BannerPattern.arches:
        _arches(canvas, size, _dark ? 0.28 : 0.35);
    }
  }

  /// Treillis d'étoiles à 8 branches (deux carrés croisés), maille 32.
  void _stars(Canvas canvas, Size size, double opacity) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = ImtidadColors.gold.withValues(alpha: opacity);
    const cell = 32.0;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        final c = Offset(x + 16, y + 16);
        final square = Rect.fromCenter(center: c, width: 16, height: 16);
        canvas.drawRect(square, p);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.pi / 4);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: 16, height: 16),
          p,
        );
        canvas.restore();
        canvas.drawLine(Offset(x, c.dy), Offset(x + 4.7, c.dy), p);
        canvas.drawLine(Offset(x + 27.3, c.dy), Offset(x + 32, c.dy), p);
        canvas.drawLine(Offset(c.dx, y), Offset(c.dx, y + 4.7), p);
        canvas.drawLine(Offset(c.dx, y + 27.3), Offset(c.dx, y + 32), p);
      }
    }
  }

  /// Frise de zellige : étoiles dorées et losanges ivoire sur émeraude.
  void _frieze(Canvas canvas, Size size, double band) {
    final top = size.height - band;
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, band),
      Paint()..color = ImtidadColors.emerald,
    );
    final gold = Paint()..color = ImtidadColors.gold;
    final ivory = Paint()..color = ImtidadColors.ivory;
    final dot = Paint()..color = ImtidadColors.emerald;
    final s = band; // une tuile carrée par motif
    for (var x = 0.0; x < size.width; x += s) {
      final c = Offset(x + s / 2, top + s / 2);
      final r = s * 0.45, k = s * 0.125;
      final star = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + k, c.dy - k)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + k, c.dy + k)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - k, c.dy + k)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - k, c.dy - k)
        ..close();
      canvas.drawPath(star, gold);
      final d = s * 0.2;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - d)
          ..lineTo(c.dx + d, c.dy)
          ..lineTo(c.dx, c.dy + d)
          ..lineTo(c.dx - d, c.dy)
          ..close(),
        ivory,
      );
      canvas.drawCircle(c, s * 0.08, dot);
    }
  }

  /// Arcades en fer à cheval le long du bas du bandeau.
  void _arches(Canvas canvas, Size size, double opacity) {
    final color = ImtidadColors.gold.withValues(alpha: opacity);
    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = color;
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color;
    final fill = Paint()..color = color;
    final h = size.height;
    for (var x = 0.0; x < size.width; x += 40) {
      Path arch(double inset, double ry) {
        final left = x + 4 + inset, right = x + 36 - inset;
        final cy = h - 20;
        return Path()
          ..moveTo(left, h)
          ..lineTo(left, cy)
          ..arcTo(
            Rect.fromCenter(
              center: Offset(x + 20, cy),
              width: right - left,
              height: ry * 2,
            ),
            math.pi * 0.95,
            math.pi * 1.1,
            false,
          )
          ..lineTo(right, h);
      }

      canvas.drawPath(arch(0, 18), outer);
      canvas.drawPath(arch(5, 13), inner);
      final c = Offset(x + 20, h - 26);
      canvas.drawRect(Rect.fromCenter(center: c, width: 6, height: 6), fill);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 6, height: 6),
        fill,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BannerPainter old) =>
      old.pattern != pattern || old.brightness != brightness;
}
