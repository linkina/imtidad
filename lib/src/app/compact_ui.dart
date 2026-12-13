import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Briques de la présentation compacte de l'Accueil, reprises par les
/// onglets Wird, Hifz, Adhkar et Siyam : grande carte en dégradé, vignettes,
/// bandeaux fins, titres de section et raccourcis en tuiles.

/// Icône de section sur un carré teinté de sa couleur.
class TintedIcon extends StatelessWidget {
  const TintedIcon(this.icon, this.color, {super.key, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tint(color, Theme.of(context).brightness),
      borderRadius: BorderRadius.circular(size * 0.28),
    ),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

/// Dégradé de la grande carte d'une section, du plus clair au plus foncé.
List<Color> heroColors(Color c) => [
  Color.lerp(c, Colors.white, 0.12)!,
  Color.lerp(c, Colors.black, 0.25)!,
];

/// Grande carte en tête de page, en dégradé, avec une ombre douce.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.colors, required this.child});

  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: colors,
      ),
      boxShadow: [
        BoxShadow(
          color: colors.last.withValues(alpha: 0.25),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

/// Titre blanc et lignes de détail d'une grande carte.
class HeroTexts extends StatelessWidget {
  const HeroTexts({super.key, required this.title, this.lines = const []});

  final String title;
  final List<Widget> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      ...lines,
    ],
  );
}

/// Petite ligne de détail blanche, pour une grande carte.
class HeroLine extends StatelessWidget {
  const HeroLine(this.text, {super.key, this.bold = false});

  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: bold ? Colors.white : Colors.white70,
      fontSize: bold ? 14 : 12,
      fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
    ),
  );
}

/// Bouton principal d'une grande carte : doré sur le vert du wird, blanc
/// avec le texte de la couleur de la section ailleurs.
class HeroButton extends StatelessWidget {
  const HeroButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Couleur du texte sur fond blanc ; nul pour le bouton doré.
  final Color? color;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: color == null ? ImtidadColors.lightGold : Colors.white,
      foregroundColor: color ?? const Color(0xFF3B2A05),
      minimumSize: const Size(0, 44),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
    ),
    icon: Icon(icon),
    label: Text(label),
    onPressed: onPressed,
  );
}

/// Anneau de progression, avec le pourcentage (ou une coche) au centre.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.ratio,
    this.color = ImtidadColors.lightGold,
    this.size = 64,
    this.label,
  });

  final double ratio;
  final Color color;
  final double size;

  /// Texte au centre à la place du pourcentage.
  final String? label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        CircularProgressIndicator(
          value: ratio.clamp(0, 1).toDouble(),
          strokeWidth: size / 10.5,
          strokeCap: StrokeCap.round,
          color: color,
          backgroundColor: Colors.white24,
        ),
        Center(
          child: ratio >= 1 && label == null
              ? Icon(Icons.check, color: Colors.white, size: size * 0.44)
              : Padding(
                  padding: const EdgeInsets.all(8),
                  child: FittedBox(
                    child: Text(
                      label ?? '${(ratio * 100).floor()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    ),
  );
}

/// Bouton rond blanc et discret, en haut d'une grande carte.
class HeroIconButton extends StatelessWidget {
  const HeroIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white24,
      foregroundColor: Colors.white,
    ),
    iconSize: 20,
    icon: Icon(icon),
    onPressed: onPressed,
  );
}

/// Rangée de vignettes de même hauteur.
class MiniStatRow extends StatelessWidget {
  const MiniStatRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: c),
        ],
      ],
    ),
  );
}

/// Petite vignette : icône, grand chiffre, libellé court.
class MiniStat extends StatelessWidget {
  const MiniStat({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    this.onTap,
    this.footer,
    this.done = false,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback? onTap;
  final Widget? footer;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const Spacer(),
                  if (done) Icon(Icons.check_circle, color: color, size: 16),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.15,
                ),
              ),
              if (footer != null) ...[
                const Spacer(),
                const SizedBox(height: 6),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Petite barre de progression pour le bas d'une vignette.
class MiniBar extends StatelessWidget {
  const MiniBar({super.key, required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1).toDouble(),
      minHeight: 5,
      color: color,
      backgroundColor: tint(color, Theme.of(context).brightness),
    ),
  );
}

/// Ligne discrète sous une vignette (un total, par exemple).
class MiniNote extends StatelessWidget {
  const MiniNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Bandeau fin : icône, titre, une ligne de détail, flèche (ou autre
/// élément à droite, comme un interrupteur).
class CompactBanner extends StatelessWidget {
  const CompactBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle = '',
    this.onTap,
    this.trailing,
    this.subtitleLines = 1,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final int subtitleLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              TintedIcon(icon, color, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: subtitleLines,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Titre de section précédé d'un petit trait de couleur.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.color, this.trailing});

  final String text;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: color ?? theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Un raccourci : icône, libellé, détail (infobulle ou 2e ligne), action.
typedef Shortcut = ({
  IconData icon,
  String label,
  String sub,
  Color color,
  VoidCallback? onTap,
});

/// Raccourcis en tuiles verticales (icône au-dessus du libellé), sur 4
/// colonnes comme l'Accès rapide de l'Accueil.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid({super.key, required this.items, this.columns = 4});

  final List<Shortcut> items;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 0.86,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final s in items)
          Card(
            margin: EdgeInsets.zero,
            child: Tooltip(
              message: s.sub,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: s.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TintedIcon(s.icon, s.color, size: 38),
                      const SizedBox(height: 6),
                      Text(
                        s.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Raccourcis en tuiles horizontales (icône à côté du libellé), deux par
/// ligne : pour les libellés plus longs.
class ShortcutPairs extends StatelessWidget {
  const ShortcutPairs({super.key, required this.items});

  final List<Shortcut> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile(Shortcut s) => Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: s.onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              TintedIcon(s.icon, s.color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(items[i])),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < items.length
                      ? tile(items[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
