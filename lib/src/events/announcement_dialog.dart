import 'package:material_ui/material_ui.dart';

import '../app/popup.dart';
import '../app/theme.dart';

/// Ligne d'une annonce : pastille (nombre ou icône), titre, sous-titre,
/// mise en valeur dorée pour le jour ou le mois en cours.
class AnnouncementRow {
  const AnnouncementRow({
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

/// Bouton d'une annonce ; [onPressed] null le grise.
class AnnouncementAction {
  const AnnouncementAction(this.label, this.onPressed, {this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
}

/// Annonce (jours blancs, Ramadan, mois sacrés, Aïd, Al-Kahf, défis) dans
/// le style commun des pop-up : petit titre doré, grand titre, lignes de
/// dates, verset ou hadith, texte, boutons et rappel en bas.
class AnnouncementDialog extends StatelessWidget {
  const AnnouncementDialog({
    super.key,
    required this.icon,
    required this.color,
    this.label,
    required this.title,
    this.rows = const [],
    this.frame,
    this.body,
    this.primary,
    this.secondary,
    this.footer,
    this.onClose,
  });

  final IconData icon;

  /// Couleur de l'étoile et des pastilles.
  final Color color;
  final String? label;
  final String title;
  final List<AnnouncementRow> rows;
  final Widget? frame;
  final String? body;
  final AnnouncementAction? primary;
  final AnnouncementAction? secondary;
  final Widget? footer;

  /// Croix de fermeture : ferme sans réponse par défaut.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final primary = this.primary;
    final secondary = this.secondary;
    return PopupDialog(
      icon: icon,
      color: color,
      label: label,
      title: Text(title),
      onClose: onClose ?? () => Navigator.of(context).pop(),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in rows) _Row(r, color),
          if (rows.isNotEmpty && frame != null) const SizedBox(height: 6),
          ?frame,
          if (body != null && body!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 15, height: 1.4),
            ),
          ],
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
      actions: [
        if (primary != null)
          FilledButton(
            onPressed: primary.onPressed,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (primary.icon != null) Icon(primary.icon, size: 20),
                Flexible(child: Text(primary.label)),
              ],
            ),
          ),
        if (secondary != null)
          TextButton(
            onPressed: secondary.onPressed,
            child: Text(secondary.label, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.row, this.color);

  final AnnouncementRow row;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gold = popupGold(theme.brightness);
    final current = row.current;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: current ? ImtidadColors.gold.withValues(alpha: 0.12) : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: current ? ImtidadColors.gold : theme.dividerColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: row.icon != null
                ? Icon(row.icon, color: Colors.white, size: 20)
                : Text(
                    row.badge ?? '',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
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
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  row.subtitle,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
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
