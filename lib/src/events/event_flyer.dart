import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'event_flyer_art.dart';
import 'event_tones.dart';

/// Couleurs d'une annonce : blanc, or et la teinte de l'événement ;
/// version foncée pour le mode sombre.
class EventFlyerColors {
  const EventFlyerColors._({
    required this.top,
    required this.surface,
    required this.border,
    required this.title,
    required this.text,
    required this.accent,
    required this.gold,
    required this.pill,
    required this.pillInk,
    required this.panel,
    required this.panelEdge,
    required this.panelInk,
    required this.wave,
    required this.close,
    required this.button,
    required this.arch,
  });

  /// Haut du fond, qui fond vers [surface].
  final Color top;
  final Color surface;
  final Color border;
  final Color title;
  final Color text;

  /// Couleur des icônes et de l'interrupteur.
  final Color accent;
  final Color gold;

  /// Pastilles beiges : petit titre et source.
  final Color pill;
  final Color pillInk;

  /// Cadre du verset, du centre vers le bord.
  final Color panel;
  final Color panelEdge;
  final Color panelInk;
  final Color wave;
  final Color close;

  /// Dégradé du bouton principal.
  final List<Color> button;

  /// Ciel de l'arche, de haut en bas.
  final List<Color> arch;

  factory EventFlyerColors._light(EventTone t) {
    Color mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;
    return EventFlyerColors._(
      top: t.background,
      surface: mix(t.background, Colors.white, 0.86),
      border: Colors.white,
      title: const Color(0xFF0F3D44),
      text: const Color(0xFF35525A),
      accent: t.button.first,
      gold: const Color(0xFFE0AE5C),
      pill: const Color(0xFFFCEBD2),
      pillInk: const Color(0xFF5E3D14),
      panel: mix(t.background, Colors.white, 0.5),
      panelEdge: mix(t.background, t.art, 0.05),
      panelInk: const Color(0xFF14292D),
      wave: t.art,
      close: Colors.white.withValues(alpha: 0.85),
      button: t.button,
      arch: [t.art, mix(t.art, Colors.white, 0.3), const Color(0xFFFFF0DA)],
    );
  }

  factory EventFlyerColors._dark(EventTone t) {
    Color mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;
    const night = Color(0xFF0D171E);
    final top = mix(t.art, night, 0.62);
    final surface = mix(t.art, night, 0.84);
    final accent = mix(t.art, Colors.white, 0.35);
    return EventFlyerColors._(
      top: top,
      surface: surface,
      border: mix(top, accent, 0.25),
      title: const Color(0xFFF5F8F7),
      text: mix(accent, Colors.white, 0.65),
      accent: accent,
      gold: const Color(0xFFDDBB78),
      pill: const Color(0xFF453B28),
      pillInk: const Color(0xFFF5DFB4),
      panel: mix(surface, top, 0.85),
      panelEdge: mix(surface, top, 0.55),
      panelInk: const Color(0xFFF7F8F7),
      wave: mix(top, accent, 0.45),
      close: mix(top, accent, 0.18),
      button: t.button,
      arch: [t.art, mix(t.art, Colors.white, 0.3), const Color(0xFFFFF0DA)],
    );
  }

  static final _lights = {
    for (final t in EventTone.values) t: EventFlyerColors._light(t),
  };
  static final _darks = {
    for (final t in EventTone.values) t: EventFlyerColors._dark(t),
  };

  static EventFlyerColors forTone(EventTone tone, Brightness b) =>
      (b == Brightness.dark ? _darks : _lights)[tone]!;

  /// Couleurs de l'annonce qui contient [context].
  static EventFlyerColors of(BuildContext context) => forTone(
    context.dependOnInheritedWidgetOfExactType<_ToneScope>()?.tone ??
        EventTone.teal,
    Theme.of(context).brightness,
  );
}

/// Transmet la teinte de l'annonce à son contenu.
class _ToneScope extends InheritedWidget {
  const _ToneScope({required this.tone, required super.child});

  final EventTone tone;

  @override
  bool updateShouldNotify(_ToneScope old) => old.tone != tone;
}

/// Ligne de dates d'une annonce : pastille (texte ou icône), titre,
/// sous-titre, mise en valeur pour le jour ou le mois en cours.
class EventFlyerRow {
  const EventFlyerRow({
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
class EventFlyerAction {
  const EventFlyerAction(this.label, this.onPressed, {this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
}

/// Annonce d'un événement (vendredi, jours blancs, Ramadan, Aïd…) : dessin
/// dans une arche, petit titre, grand titre, dates, cadre (verset ou
/// hadith), texte, bouton et vagues en bas. Toutes les annonces passent par
/// ici ; les pop-up fonctionnelles ont leur style dans lib/src/app/popup.dart.
class EventFlyer extends StatelessWidget {
  const EventFlyer({
    super.key,
    required this.scene,
    this.tone = EventTone.teal,
    this.label,
    this.labelIcon = Icons.calendar_today_outlined,
    required this.title,
    this.rows = const [],
    this.frame,
    this.body,
    this.bodyIcon = Icons.calendar_today_outlined,
    this.primary,
    this.secondary,
    this.footer,
    this.reminder,
  });

  /// Dessin de l'arche.
  final EventScene scene;

  /// Teinte de l'événement.
  final EventTone tone;
  final String? label;
  final IconData labelIcon;
  final String title;
  final List<EventFlyerRow> rows;
  final Widget? frame;
  final String? body;
  final IconData bodyIcon;
  final EventFlyerAction? primary;
  final EventFlyerAction? secondary;

  /// Fin du contenu, au-dessus des boutons.
  final Widget? footer;

  /// Interrupteur sous les boutons ([FlyerSwitch]).
  final Widget? reminder;

  @override
  Widget build(BuildContext context) {
    final c = EventFlyerColors.forTone(tone, Theme.of(context).brightness);
    final radius = BorderRadius.circular(30);
    final content = Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 148,
          child: CustomPaint(painter: FlyerArchPainter(scene, c)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(children: _content(c)),
        ),
      ],
    );
    final buttons = Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 44),
      child: Column(mainAxisSize: MainAxisSize.min, children: _buttons(c)),
    );
    return _ToneScope(
      tone: tone,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.34],
                colors: [c.top, c.surface],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 36,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 74,
                    child: CustomPaint(painter: FlyerWavesPainter(c)),
                  ),
                  if (MediaQuery.sizeOf(context).height < 480)
                    // Écran très bas (paysage) : tout défile.
                    SingleChildScrollView(
                      child: Column(children: [content, buttons]),
                    )
                  else
                    // Les boutons restent visibles sous un long contenu.
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          // Le texte coupé s'estompe avant les boutons.
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (box) => LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: const [Colors.white, Color(0x00FFFFFF)],
                              stops: [1 - 18 / math.max(box.height, 36), 1],
                            ).createShader(box),
                            child: SingleChildScrollView(child: content),
                          ),
                        ),
                        buttons,
                      ],
                    ),
                  PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      style: IconButton.styleFrom(
                        backgroundColor: c.close,
                        elevation: 3,
                        shadowColor: Colors.black38,
                      ),
                      icon: Icon(Icons.close, color: c.title, size: 22),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: c.border, width: 1.5),
                        ),
                      ),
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

  List<Widget> _content(EventFlyerColors c) => [
    if (label != null) ...[
      FlyerPill(label!, icon: labelIcon, fontSize: 14),
      const SizedBox(height: 10),
    ],
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CustomPaint(size: const Size(20, 22), painter: FlyerLeafPainter(c)),
        const SizedBox(width: 12),
        Flexible(
          child: Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              textWidthBasis: TextWidthBasis.longestLine,
              style: TextStyle(
                color: c.title,
                fontSize: 26,
                height: 1.3,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        CustomPaint(
          size: const Size(20, 22),
          painter: FlyerLeafPainter(c, flip: true),
        ),
      ],
    ),
    if (rows.isNotEmpty) const SizedBox(height: 16),
    for (final r in rows) _Row(r, c),
    if (frame != null) ...[const SizedBox(height: 14), frame!],
    if (body?.isNotEmpty ?? false) ...[
      const SizedBox(height: 18),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(bodyIcon, color: c.accent, size: 22),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              body!,
              textWidthBasis: TextWidthBasis.longestLine,
              style: TextStyle(color: c.text, fontSize: 15.5, height: 1.45),
            ),
          ),
        ],
      ),
    ],
    if (footer != null) ...[const SizedBox(height: 6), footer!],
  ];

  List<Widget> _buttons(EventFlyerColors c) {
    final primary = this.primary;
    final secondary = this.secondary;
    return [
      if (primary != null) _PrimaryButton(primary, c),
      if (secondary != null) ...[
        const SizedBox(height: 6),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: c.accent),
          onPressed: secondary.onPressed,
          child: Text(secondary.label),
        ),
      ],
      if (reminder != null) ...[const SizedBox(height: 10), reminder!],
    ];
  }
}

/// Pastille beige : petit titre, ou source d'un texte.
class FlyerPill extends StatelessWidget {
  const FlyerPill(this.text, {super.key, this.icon, this.fontSize = 13});

  final String text;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = EventFlyerColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.pill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: fontSize + 4, color: c.pillInk),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                textWidthBasis: TextWidthBasis.longestLine,
                style: TextStyle(
                  color: c.pillInk,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cadre pâle des versets et hadiths.
class FlyerPanel extends StatelessWidget {
  const FlyerPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = EventFlyerColors.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: RadialGradient(radius: 1.3, colors: [c.panel, c.panelEdge]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: c.border.withValues(alpha: 0.7)),
      ),
      child: child,
    );
  }
}

/// Interrupteur de rappel : cloche, texte et bouton à bascule.
class FlyerSwitch extends StatelessWidget {
  const FlyerSwitch({
    super.key,
    required this.label,
    this.detail,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// Précision sous le texte (heure du rappel).
  final String? detail;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = EventFlyerColors.of(context);
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: c.button.first,
            ),
            const SizedBox(width: 12),
            Icon(Icons.notifications_none, color: c.accent, size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: c.text, fontSize: 15)),
                  if (detail != null)
                    Text(
                      detail!,
                      style: TextStyle(
                        color: c.text.withValues(alpha: 0.8),
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton principal arrondi, en dégradé.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton(this.action, this.c);

  final EventFlyerAction action;
  final EventFlyerColors c;

  @override
  Widget build(BuildContext context) {
    final enabled = action.onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: enabled ? null : c.panelEdge,
        gradient: enabled
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: c.button,
              )
            : null,
        boxShadow: [
          if (enabled)
            BoxShadow(
              color: c.button.last.withValues(alpha: 0.2),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 54),
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledForegroundColor: c.accent,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
          textStyle: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        icon: action.icon == null ? null : Icon(action.icon, size: 22),
        label: Text(action.label, textAlign: TextAlign.center),
        onPressed: action.onPressed,
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.row, this.c);

  final EventFlyerRow row;
  final EventFlyerColors c;

  @override
  Widget build(BuildContext context) {
    final current = row.current;
    final ink = current ? Colors.white : c.accent;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: current ? c.panel : c.panel.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: current ? c.accent.withValues(alpha: 0.6) : c.panelEdge,
          width: current ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: current ? c.button.first : c.panelEdge,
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
                  style: TextStyle(
                    color: c.title,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  row.subtitle,
                  style: TextStyle(color: c.text, fontSize: 13),
                ),
              ],
            ),
          ),
          if (row.done) Icon(Icons.check_circle, color: c.accent, size: 22),
        ],
      ),
    );
  }
}
