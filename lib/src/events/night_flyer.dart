import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Fond des fenêtres « flyer de nuit » (jours blancs, mois sacrés).
const nightFlyerGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF233A66), Color(0xFF15254A), Color(0xFF0B1328)],
);

/// Pleine lune lumineuse et petites étoiles, en haut côté début de ligne.
class FullMoonPainter extends CustomPainter {
  const FullMoonPainter({this.rtl = false, this.crescent = false});

  final bool rtl;

  /// Croissant (début du mois) au lieu de la pleine lune.
  final bool crescent;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.11;
    // Côté début de ligne, à l'opposé de la croix.
    final c = Offset(rtl ? size.width - r * 1.25 : r * 1.25, r * 1.25);
    // Halo.
    for (final (k, a) in const [(2.6, 0.04), (1.9, 0.06), (1.4, 0.09)]) {
      canvas.drawCircle(
        c,
        r * k,
        Paint()..color = const Color(0xFFFFF4D6).withValues(alpha: a),
      );
    }
    // Disque de la lune, éclairé un peu de biais.
    final rect = Rect.fromCircle(center: c, radius: r);
    if (crescent) {
      final disc = Path()..addOval(rect);
      final cut = Path()
        ..addOval(
          Rect.fromCircle(center: c + Offset(r * 0.45, -r * 0.2), radius: r),
        );
      canvas.drawPath(
        Path.combine(PathOperation.difference, disc, cut),
        Paint()..color = const Color(0xFFFFF4D6).withValues(alpha: 0.7),
      );
    } else {
      _fullMoon(canvas, c, r, rect);
    }
    _stars(canvas, size, c, r);
  }

  void _fullMoon(Canvas canvas, Offset c, double r, Rect rect) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            const Color(0xFFFFF8E7).withValues(alpha: 0.55),
            const Color(0xFFE9D9A6).withValues(alpha: 0.30),
          ],
        ).createShader(rect),
    );
    // Quelques « mers » à peine visibles.
    final sea = Paint()..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawCircle(c + Offset(-r * 0.3, -r * 0.2), r * 0.22, sea);
    canvas.drawCircle(c + Offset(r * 0.25, r * 0.3), r * 0.16, sea);
    canvas.drawCircle(c + Offset(r * 0.35, -r * 0.35), r * 0.1, sea);
  }

  void _stars(Canvas canvas, Size size, Offset c, double r) {
    // Étoiles, toujours aux mêmes places.
    final rnd = math.Random(13);
    final star = Paint()..color = Colors.white;
    for (var i = 0; i < 28; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * size.height * 0.55,
      );
      if ((p - c).distance < r * 2.2) continue;
      canvas.drawCircle(
        p,
        0.6 + rnd.nextDouble() * 1.2,
        star
          ..color = Colors.white.withValues(
            alpha: 0.2 + rnd.nextDouble() * 0.4,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(FullMoonPainter old) =>
      old.rtl != rtl || old.crescent != crescent;
}

/// Couleurs et dessin d'un flyer : nuit bleue et pleine lune (jours
/// blancs) ou nuit émeraude, croissant et étoiles (mois sacrés).
class NightFlyerStyle {
  const NightFlyerStyle({
    required this.gradient,
    required this.accent,
    required this.button,
    required this.badgeInk,
    required this.art,
    this.squareBadges = false,
  });

  final LinearGradient gradient;
  final Color accent;
  final Color button;
  final Color badgeInk;
  final CustomPainter Function(bool rtl) art;

  /// Pastilles carrées arrondies au lieu de rondes.
  final bool squareBadges;

  static final moon = NightFlyerStyle(
    gradient: nightFlyerGradient,
    accent: ImtidadColors.lightGold,
    button: ImtidadColors.deepGold,
    badgeInk: const Color(0xFF15254A),
    art: (rtl) => FullMoonPainter(rtl: rtl),
  );

  static final indigo = NightFlyerStyle(
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3B2F6E), Color(0xFF271F50), Color(0xFF120E2A)],
    ),
    accent: const Color(0xFFF2C879),
    button: const Color(0xFFC48A2C),
    badgeInk: const Color(0xFF271F50),
    art: (rtl) => LanternsPainter(rtl: rtl),
  );

  static final emerald = NightFlyerStyle(
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1F5E55), Color(0xFF14433D), Color(0xFF082421)],
    ),
    accent: const Color(0xFFEBC9A4),
    button: const Color(0xFFB07A52),
    badgeInk: const Color(0xFF14433D),
    art: (rtl) => SacredArtPainter(rtl: rtl),
    squareBadges: true,
  );
}

/// Croissant fin et trois lanternes suspendues, d'une lumière chaude.
class LanternsPainter extends CustomPainter {
  const LanternsPainter({this.rtl = false});

  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const warm = Color(0xFFFFD98A);
    final w = size.width;
    double x(double v) => rtl ? w - v : v;
    // Croissant, côté début de ligne (à l'opposé de la croix).
    final r = w * 0.085;
    final c = Offset(x(w * 0.13), r * 1.9);
    canvas.drawCircle(
      c,
      r * 1.8,
      Paint()..color = warm.withValues(alpha: 0.06),
    );
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final cut = Path()
      ..addOval(
        Rect.fromCircle(
          center: c + Offset((rtl ? -1 : 1) * r * 0.45, -r * 0.15),
          radius: r * 0.9,
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, disc, cut),
      Paint()..color = warm.withValues(alpha: 0.8),
    );
    // Lanternes : fil, chapeau, corps arrondi qui luit, pointe.
    // Toutes du côté du croissant, pour laisser le titre libre.
    for (final (fx, len, s) in const [(0.28, 0.02, 0.75), (0.37, 0.07, 0.6)]) {
      final cx = x(w * fx);
      final top = w * len;
      final bw = w * 0.07 * s;
      final bh = w * 0.11 * s;
      final string = Paint()
        ..color = warm.withValues(alpha: 0.35)
        ..strokeWidth = 1;
      canvas.drawLine(Offset(cx, 0), Offset(cx, top), string);
      final body = Rect.fromCenter(
        center: Offset(cx, top + bh * 0.2 + bh / 2),
        width: bw,
        height: bh,
      );
      canvas.drawCircle(
        body.center,
        bh * 0.9,
        Paint()..color = warm.withValues(alpha: 0.07),
      );
      final cap = Path()
        ..moveTo(cx - bw * 0.35, top + bh * 0.2)
        ..lineTo(cx + bw * 0.35, top + bh * 0.2)
        ..lineTo(cx, top)
        ..close();
      canvas.drawPath(cap, Paint()..color = warm.withValues(alpha: 0.55));
      canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(bw * 0.45)),
        Paint()..color = warm.withValues(alpha: 0.30),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          body.deflate(bw * 0.18),
          Radius.circular(bw * 0.3),
        ),
        Paint()..color = warm.withValues(alpha: 0.45),
      );
      final tip = Path()
        ..moveTo(cx - bw * 0.2, body.bottom)
        ..lineTo(cx + bw * 0.2, body.bottom)
        ..lineTo(cx, body.bottom + bh * 0.18)
        ..close();
      canvas.drawPath(tip, Paint()..color = warm.withValues(alpha: 0.55));
    }
    // Étoiles.
    final rnd = math.Random(9);
    for (var i = 0; i < 22; i++) {
      final p = Offset(
        rnd.nextDouble() * w,
        size.height * 0.12 + rnd.nextDouble() * size.height * 0.5,
      );
      canvas.drawCircle(
        p,
        0.6 + rnd.nextDouble(),
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.15 + rnd.nextDouble() * 0.35,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(LanternsPainter old) => old.rtl != rtl;
}

/// Croissant qui tient une étoile à huit branches, et frise d'étoiles à
/// huit branches en haut, très légère.
class SacredArtPainter extends CustomPainter {
  const SacredArtPainter({this.rtl = false});

  final bool rtl;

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
  void paint(Canvas canvas, Size size) {
    const glow = Color(0xFFFFE9CF);
    // Frise : une rangée d'étoiles en filigrane le long du haut.
    final line = Paint()
      ..color = glow.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final step = size.width / 7;
    for (var row = 0; row < 2; row++) {
      for (var i = -1; i < 9; i++) {
        final c = Offset(
          i * step + (row.isOdd ? step / 2 : 0),
          18 + row * step * 0.9,
        );
        canvas.drawPath(star8(c, step * 0.34), line);
      }
    }
    // Croissant et étoile, côté début de ligne (à l'opposé de la croix).
    final r = size.width * 0.12;
    final c = Offset(rtl ? size.width - r * 1.4 : r * 1.4, r * 1.5);
    canvas.drawCircle(
      c,
      r * 2.0,
      Paint()..color = glow.withValues(alpha: 0.05),
    );
    canvas.drawCircle(
      c,
      r * 1.45,
      Paint()..color = glow.withValues(alpha: 0.07),
    );
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final dir = rtl ? -1.0 : 1.0;
    final cut = Path()
      ..addOval(
        Rect.fromCircle(
          center: c + Offset(dir * r * 0.42, -r * 0.12),
          radius: r * 0.86,
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, disc, cut),
      Paint()..color = glow.withValues(alpha: 0.85),
    );
    canvas.drawPath(
      star8(c + Offset(dir * r * 0.5, -r * 0.05), r * 0.32),
      Paint()..color = glow.withValues(alpha: 0.85),
    );
    // Quelques étoiles.
    final rnd = math.Random(7);
    for (var i = 0; i < 20; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        size.height * 0.15 + rnd.nextDouble() * size.height * 0.5,
      );
      if ((p - c).distance < r * 2.2) continue;
      canvas.drawCircle(
        p,
        0.6 + rnd.nextDouble(),
        Paint()..color = glow.withValues(alpha: 0.15 + rnd.nextDouble() * 0.3),
      );
    }
  }

  @override
  bool shouldRepaint(SacredArtPainter old) => old.rtl != rtl;
}

/// Ligne d'un flyer de nuit : rond à gauche (texte ou icône), titre,
/// sous-titre, mise en valeur dorée pour le jour ou le mois en cours.
class NightFlyerRow {
  const NightFlyerRow({
    required this.title,
    required this.subtitle,
    this.badge,
    this.icon,
    this.current = false,
    this.done = false,
  });

  final String title;
  final String subtitle;
  final String? badge;
  final IconData? icon;
  final bool current;
  final bool done;
}

/// Bouton principal d'un flyer de nuit ; [onPressed] null le grise.
class NightFlyerAction {
  const NightFlyerAction(this.label, this.onPressed, {this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
}

/// Fenêtre « flyer de nuit » : ciel bleu nuit, lune, petit titre doré,
/// grand titre, lignes de dates, cadre (verset ou hadith), texte, bouton
/// doré, lien secondaire et rappel en bas.
class NightFlyer extends StatelessWidget {
  const NightFlyer({
    super.key,
    required this.label,
    required this.title,
    this.rows = const [],
    this.frame,
    this.body,
    this.primary,
    this.secondary,
    this.footer,
    this.style,
    this.artHeight = 0,
  });

  final String label;
  final String title;
  final List<NightFlyerRow> rows;
  final Widget? frame;
  final String? body;
  final NightFlyerAction? primary;
  final NightFlyerAction? secondary;
  final Widget? footer;

  /// Couleurs et dessin ; pleine lune bleue par défaut.
  final NightFlyerStyle? style;

  /// Place laissée au dessin entre la croix et le petit titre.
  final double artHeight;

  static const ink = Colors.white;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final st = style ?? NightFlyerStyle.moon;
    final gold = st.accent;
    final primary = this.primary;
    final secondary = this.secondary;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(vertical: 24),
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.5),
            gradient: st.gradient,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: st.art(rtl))),
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
                  child: Column(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          icon: const Icon(Icons.close, color: ink),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      SizedBox(height: artHeight),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: gold,
                          fontSize: 13,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (rows.isNotEmpty) const SizedBox(height: 18),
                      for (final r in rows) _Row(r, st),
                      if (frame != null) ...[
                        const SizedBox(height: 14),
                        frame!,
                      ],
                      if (body != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          body!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ink.withValues(alpha: 0.88),
                            fontSize: 16,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (primary != null)
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: st.button,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.white.withValues(
                                alpha: 0.12,
                              ),
                              disabledForegroundColor: gold,
                              textStyle: TextStyle(
                                fontFamily: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.fontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: primary.icon == null
                                ? null
                                : Icon(primary.icon),
                            label: Text(primary.label),
                            onPressed: primary.onPressed,
                          ),
                        ),
                      if (secondary != null) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: gold,
                            disabledForegroundColor: gold,
                          ),
                          onPressed: secondary.onPressed,
                          child: Text(secondary.label),
                        ),
                      ],
                      if (footer != null) ...[
                        const SizedBox(height: 8),
                        footer!,
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.row, this.style);

  final NightFlyerRow row;
  final NightFlyerStyle style;

  @override
  Widget build(BuildContext context) {
    final gold = style.accent;
    final ink = style.badgeInk;
    final current = row.current;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: current
            ? gold.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: current ? gold : Colors.white.withValues(alpha: 0.14),
          width: current ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: style.squareBadges ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: style.squareBadges
                  ? BorderRadius.circular(12)
                  : null,
              color: current ? gold : Colors.white.withValues(alpha: 0.85),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: current ? 0.35 : 0.15),
                  blurRadius: 12,
                ),
              ],
            ),
            child: row.icon != null
                ? Icon(row.icon, color: ink, size: 20)
                : Text(
                    row.badge ?? '',
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  row.subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (row.done) Icon(Icons.check_circle, color: gold, size: 22),
        ],
      ),
    );
  }
}
