import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/soft_tones.dart';
import 'challenge_art.dart';

/// Carte d'un défi sur l'Accueil, d'après les modèles de Sarah : fond doux
/// et dessin de la teinte du défi, barre d'avancement, bouton ; une fois le
/// défi terminé, barre verte, coche et pastille « Terminé ».
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({
    super.key,
    required this.art,
    required this.tone,
    required this.title,
    this.when,
    required this.count,
    required this.ratio,
    this.done = false,
    required this.action,
    this.icon,
    required this.width,
    required this.onTap,
  });

  final ChallengeArt art;
  final SoftTone tone;
  final String title;
  final String? when;

  /// Avancement écrit : « 12 / 110 versets ».
  final String count;

  /// Avancement de la barre ; null sans nombre à atteindre : pas de barre.
  final double? ratio;
  final bool done;

  /// Texte du bouton.
  final String action;

  /// Icône du bouton ; un chapelet si null.
  final IconData? icon;
  final double width;
  final VoidCallback onTap;

  /// Hauteur d'une carte ; elle suit la taille de texte du téléphone.
  static double heightOf(BuildContext context) =>
      66 + MediaQuery.textScalerOf(context).scale(106);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF0F3D44);
    final accent = dark ? tone.darkAccent : tone.art;
    final edge = done ? challengeDoneGreen : accent;
    // Bouton vert pour la lecture du soir aussi, comme sur le modèle.
    final button = art == ChallengeArt.moon ? SoftTone.teal : tone;
    final radius = BorderRadius.circular(20);
    return Container(
      width: width,
      height: heightOf(context),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: edge.withValues(alpha: dark ? 0.10 : 0.20),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: dark ? tone.darkSurface : tone.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: edge.withValues(alpha: dark ? 0.45 : 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          child: InkWell(
            onTap: onTap,
            child: CustomPaint(
              painter: ChallengeArtPainter(
                art,
                tone,
                rtl: Directionality.of(context) == TextDirection.rtl,
                dark: dark,
                done: done,
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            // Place du dessin.
                            padding: const EdgeInsetsDirectional.only(end: 70),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleMedium?.copyWith(
                                    color: ink,
                                    height: 1.25,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (when != null)
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        when!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall?.copyWith(
                                          color: ink.withValues(alpha: 0.72),
                                          height: 1.25,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (ratio != null) _bar(accent, dark),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                count,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium?.copyWith(
                                  color: ink,
                                  height: 1.2,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (done)
                              _pill(
                                label: l10n.challengeComplete,
                                leading: const Icon(Icons.check, size: 17),
                                ink: dark
                                    ? const Color(0xFF7FE08F)
                                    : const Color(0xFF167A2B),
                                fill: [
                                  for (var i = 0; i < 2; i++)
                                    challengeDoneGreen.withValues(
                                      alpha: dark ? 0.24 : 0.20,
                                    ),
                                ],
                              )
                            else
                              _pill(
                                label: action,
                                leading: icon == null
                                    ? const CustomPaint(
                                        size: Size.square(17),
                                        painter: BeadsPainter(Colors.white),
                                      )
                                    : Icon(icon, size: 17),
                                ink: Colors.white,
                                fill: button.button,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (done)
                    const PositionedDirectional(
                      top: 10,
                      end: 10,
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: challengeDoneGreen,
                        child: Icon(Icons.check, size: 18, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(Color accent, bool dark) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      border: done ? null : Border.all(color: accent.withValues(alpha: 0.35)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: LinearProgressIndicator(
        minHeight: 7,
        value: ratio,
        color: done
            ? challengeDoneGreen
            : dark
            ? tone.darkAccent
            : tone.button.first,
        backgroundColor: Colors.white.withValues(alpha: dark ? 0.10 : 0.75),
      ),
    ),
  );

  Widget _pill({
    required String label,
    required Widget leading,
    required Color ink,
    required List<Color> fill,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: fill),
      borderRadius: BorderRadius.circular(20),
    ),
    child: IconTheme(
      data: IconThemeData(color: ink),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: ink,
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
