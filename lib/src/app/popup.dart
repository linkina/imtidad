import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'theme.dart';

/// Style commun des pop-up fonctionnelles, choisi par Sarah (« Épuré ») :
/// carte unie, icône dans un rond teinté, titre centré, boutons larges.
/// Toute nouvelle pop-up passe par [PopupDialog] ou [showPopupSheet]. Les
/// annonces d'événements ont leur propre style (lib/src/events).

/// Rouge des actions qui effacent ou font quitter.
const popupDanger = Color(0xFFD9483B);

/// Carte de la pop-up : icône (ou poignée pour une feuille), titre, puis
/// [body].
class PopupFrame extends StatelessWidget {
  const PopupFrame({
    super.key,
    this.icon,
    required this.body,
    this.color,
    this.title,
    this.sheet = false,
  });

  /// Icône du rond teinté ; les feuilles du bas n'en ont pas.
  final IconData? icon;

  /// Couleur de l'icône (vert de l'app par défaut).
  final Color? color;
  final Widget? title;

  /// Pop-up collée au bas de l'écran : coins arrondis en haut seulement.
  final bool sheet;

  /// Contenu ; il peut défiler, le titre reste en place.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.primary;
    final radius = sheet
        ? const BorderRadius.vertical(top: Radius.circular(28))
        : BorderRadius.circular(28);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Material(
        color: popupSurface(theme.brightness),
        clipBehavior: Clip.antiAlias,
        borderRadius: radius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sheet) ...[
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
            ] else ...[
              const SizedBox(height: 24),
              if (icon != null) ...[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: tint(color, theme.brightness),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const SizedBox(height: 14),
              ],
            ],
            if (title != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Semantics(
                  header: true,
                  child: DefaultTextStyle(
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge!.copyWith(
                      fontSize: 21,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                    child: title!,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Flexible(child: body),
          ],
        ),
      ),
    );
  }
}

/// Pop-up au centre de l'écran, à ouvrir avec `showDialog`. Les boutons
/// prennent toute la largeur, le bouton principal en premier.
class PopupDialog extends StatelessWidget {
  const PopupDialog({
    super.key,
    required this.icon,
    this.color,
    this.danger = false,
    this.title,
    this.content,
    this.actions = const [],
  });

  final IconData icon;
  final Color? color;

  /// Action qui efface ou fait quitter : icône et bouton rouges.
  final bool danger;
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var content = this.content;
    if (content is Text) {
      content = DefaultTextStyle(
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge!.copyWith(
          height: 1.45,
          color: title == null
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSurfaceVariant,
        ),
        child: content,
      );
    } else if (content != null) {
      content = DefaultTextStyle(
        style: theme.textTheme.bodyMedium!,
        child: content,
      );
    }
    final body = content == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: SizedBox(width: double.infinity, child: content),
          );
    final buttons = _buttons(theme);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: LayoutBuilder(
          builder: (context, box) => PopupFrame(
            icon: icon,
            color: danger ? popupDanger : color,
            title: title,
            // Peu de hauteur (clavier, paysage) : les boutons défilent avec
            // le reste au lieu de prendre toute la place.
            body: box.maxHeight < 420
                ? SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [body, buttons],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: SingleChildScrollView(child: body)),
                      buttons,
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buttons(ThemeData theme) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final font = theme.textTheme.labelLarge;
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? popupDanger : theme.colorScheme.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: shape,
            textStyle: font?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurfaceVariant,
            minimumSize: const Size.fromHeight(46),
            shape: shape,
            textStyle: font?.copyWith(fontSize: 15),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            for (final a in actions)
              if (a is FilledButton) a,
            for (final a in actions)
              if (a is! FilledButton) a,
          ],
        ),
      ),
    );
  }
}

/// Sépare « Question ? Précision. » en titre et texte. Sans question courte
/// au début, tout reste en texte.
(String?, String?) splitQuestion(String text) {
  final end = text.indexOf(RegExp('[?؟]')) + 1;
  if (end == 0 || end > 70) return (null, text);
  final rest = text.substring(end).trim();
  return (text.substring(0, end), rest.isEmpty ? null : rest);
}

/// Demande de confirmation : la question en titre, l'action, puis Annuler.
/// Renvoie false si la pop-up est fermée sans réponse.
Future<bool> showPopupConfirm(
  BuildContext context, {
  required IconData icon,
  required String text,
  required String action,
  Color? color,
  bool danger = false,
}) async {
  final (title, body) = splitQuestion(text);
  return await showDialog<bool>(
        context: context,
        builder: (context) => PopupDialog(
          icon: icon,
          color: color,
          danger: danger,
          title: title == null ? null : Text(title),
          content: body == null ? null : Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// Pop-up qui monte du bas de l'écran. [builder] donne le contenu, sans
/// titre ni poignée ; il peut défiler.
Future<T?> showPopupSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  double? heightFactor,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (context) {
    final frame = PopupFrame(
      title: title == null ? null : Text(title),
      sheet: true,
      body: Builder(builder: builder),
    );
    return heightFactor == null
        ? frame
        : FractionallySizedBox(heightFactor: heightFactor, child: frame);
  },
);

/// Lignes d'une pop-up regroupées dans un cadre fin, séparées par des
/// filets.
class PopupGroup extends StatelessWidget {
  const PopupGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const Divider(height: 1),
            c,
          ],
        ],
      ),
    ),
  );
}

/// Action d'une pop-up : icône de couleur, texte, chevron.
class PopupAction extends StatelessWidget {
  const PopupAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.subtitle,
  });

  final IconData icon;
  final Color? color;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListTile(
      leading: Icon(icon, color: color ?? muted),
      title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(Icons.chevron_right, size: 20, color: muted),
      onTap: onTap,
    );
  }
}

/// Raccourci carré d'une pop-up, à mettre dans une rangée.
class PopupQuick extends StatelessWidget {
  const PopupQuick({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.semantics,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  /// Libellé complet pour les lecteurs d'écran.
  final String? semantics;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      label: semantics,
      excludeSemantics: semantics != null,
      onTap: semantics == null ? null : onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tint(color, Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
