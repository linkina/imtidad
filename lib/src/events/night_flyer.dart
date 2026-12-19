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
    this.crescent = false,
  });

  final String label;
  final String title;
  final List<NightFlyerRow> rows;
  final Widget? frame;
  final String? body;
  final NightFlyerAction? primary;
  final NightFlyerAction? secondary;
  final Widget? footer;
  final bool crescent;

  static const ink = Colors.white;
  static const gold = ImtidadColors.lightGold;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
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
            gradient: nightFlyerGradient,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: FullMoonPainter(rtl: rtl, crescent: crescent),
                  ),
                ),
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
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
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
                      for (final r in rows) _Row(r),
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
                              backgroundColor: ImtidadColors.deepGold,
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
                          style: TextButton.styleFrom(foregroundColor: gold),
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
  const _Row(this.row);

  final NightFlyerRow row;

  @override
  Widget build(BuildContext context) {
    const gold = NightFlyer.gold;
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
              shape: BoxShape.circle,
              color: current ? gold : Colors.white.withValues(alpha: 0.85),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: current ? 0.35 : 0.15),
                  blurRadius: 12,
                ),
              ],
            ),
            child: row.icon != null
                ? Icon(row.icon, color: const Color(0xFF15254A), size: 20)
                : Text(
                    row.badge ?? '',
                    style: const TextStyle(
                      color: Color(0xFF15254A),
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
          if (row.done) const Icon(Icons.check_circle, color: gold, size: 22),
        ],
      ),
    );
  }
}
