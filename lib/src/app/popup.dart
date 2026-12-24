import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'theme.dart';

/// Style commun des pop-up, choisi par Sarah (« Étoile dorée ») : étoile à
/// huit branches à cheval sur le haut, fin liseré doré, fond ivoire (ardoise
/// en sombre), titre en Amiri. Toute nouvelle pop-up passe par [PopupDialog]
/// ou [showPopupSheet].

/// Rouge des actions qui effacent ou font quitter.
const popupDanger = Color(0xFFD9483B);

/// Or des petits textes, lisible sur le fond de la pop-up.
Color popupGold(Brightness b) =>
    b == Brightness.dark ? ImtidadColors.lightGold : ImtidadColors.deepGold;

const _starSize = 84.0;
const _overlap = 40.0;

/// Carte de la pop-up : étoile, liseré, titre, filet doré puis [body].
class PopupFrame extends StatelessWidget {
  const PopupFrame({
    super.key,
    required this.icon,
    required this.body,
    this.color,
    this.label,
    this.title,
    this.sheet = false,
    this.onClose,
  });

  final IconData icon;

  /// Couleur de l'étoile (vert de l'app par défaut).
  final Color? color;

  /// Petite ligne dorée au-dessus du titre.
  final String? label;
  final Widget? title;

  /// Pop-up collée au bas de l'écran : coins arrondis en haut seulement.
  final bool sheet;

  /// Croix discrète dans le coin, si présente.
  final VoidCallback? onClose;

  /// Contenu ; il peut défiler, le titre reste en place.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.primary;
    final gold = ImtidadColors.gold.withValues(alpha: 0.45);
    Widget rule() => SizedBox(
      width: 34,
      height: 1,
      child: ColoredBox(color: ImtidadColors.gold.withValues(alpha: 0.6)),
    );
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: sheet
            ? const BorderRadius.vertical(top: Radius.circular(28))
            : BorderRadius.circular(28),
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
        borderRadius: sheet
            ? const BorderRadius.vertical(top: Radius.circular(28))
            : BorderRadius.circular(28),
        child: Stack(
          children: [
            if (!sheet)
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: gold, width: 0.9),
                      ),
                    ),
                  ),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: _starSize - _overlap + 8),
                if (label != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 5),
                    child: Text(
                      label!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: popupGold(theme.brightness),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (title != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Semantics(
                      header: true,
                      child: DefaultTextStyle(
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 24,
                          height: 1.3,
                          color: theme.colorScheme.onSurface,
                        ),
                        child: title!,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    rule(),
                    const SizedBox(width: 8),
                    Transform.rotate(
                      angle: math.pi / 4,
                      child: const SizedBox.square(
                        dimension: 6,
                        child: ColoredBox(color: ImtidadColors.gold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    rule(),
                  ],
                ),
                const SizedBox(height: 14),
                Flexible(child: body),
              ],
            ),
            if (onClose != null)
              PositionedDirectional(
                top: 10,
                end: 10,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close, size: 20),
                  color: theme.colorScheme.onSurfaceVariant,
                  onPressed: onClose,
                ),
              ),
          ],
        ),
      ),
    );
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _overlap),
          child: card,
        ),
        SizedBox.square(
          dimension: _starSize,
          child: CustomPaint(
            painter: _StarPainter(color),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
      ],
    );
  }
}

/// Étoile à huit branches (deux carrés croisés) à double filet doré.
class _StarPainter extends CustomPainter {
  const _StarPainter(this.color);

  final Color color;

  static Path _star(Offset c, double side) {
    Path square(double angle) => Path()
      ..addPolygon([
        for (var i = 0; i < 4; i++)
          c + Offset.fromDirection(angle + i * math.pi / 2, side / math.sqrt2),
      ], true);
    return Path.combine(PathOperation.union, square(0), square(math.pi / 4));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final side = size.width * 0.7;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = ImtidadColors.lightGold;
    canvas.drawPath(_star(c, side), Paint()..color = color);
    canvas.drawPath(_star(c, side), line);
    canvas.drawPath(
      _star(c, side * 0.84),
      line
        ..strokeWidth = 0.8
        ..color = ImtidadColors.lightGold.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// Pop-up au centre de l'écran, à ouvrir avec `showDialog`. Les boutons
/// prennent toute la largeur, le bouton principal en premier.
class PopupDialog extends StatelessWidget {
  const PopupDialog({
    super.key,
    required this.icon,
    this.color,
    this.danger = false,
    this.label,
    this.title,
    this.content,
    this.actions = const [],
    this.onClose,
  });

  final IconData icon;
  final Color? color;

  /// Action qui efface ou fait quitter : étoile et bouton rouges.
  final bool danger;
  final String? label;
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;
  final VoidCallback? onClose;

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
            label: label,
            title: title,
            onClose: onClose,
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
  required IconData icon,
  required WidgetBuilder builder,
  String? title,
  Color? color,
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
      icon: icon,
      color: color,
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
