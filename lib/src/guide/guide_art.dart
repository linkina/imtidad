import 'package:material_ui/material_ui.dart';

import '../app/compact_ui.dart';
import '../app/theme.dart';

/// Dessins du guide d'utilisation : de petits schémas de l'app, faits avec
/// ses propres couleurs, icônes et libellés. Ils suivent donc la langue, le
/// sens d'écriture et le mode nuit. Aucun texte coranique n'y est écrit :
/// des traits gris tiennent lieu de versets.

const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _orange = Color(0xFFF59E0B);

/// Cadre commun d'un dessin : fond teinté, contenu centré. Un dessin n'est
/// pas un vrai bouton : il ignore les appuis et les lecteurs d'écran, le
/// texte de l'étape dit déjà tout.
class ArtFrame extends StatelessWidget {
  const ArtFrame({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tint(color, Theme.of(context).brightness),
          borderRadius: BorderRadius.circular(16),
        ),
        // Largeur bornée : le dessin reste petit sur une tablette, et les
        // très grandes polices du téléphone ne le déforment pas.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// Petite carte blanche (ou ardoise la nuit) posée sur le fond teinté.
class _Paper extends StatelessWidget {
  const _Paper({
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: border ?? scheme.outline,
          width: border == null ? 1 : 2,
        ),
      ),
      child: child,
    );
  }
}

TextStyle _label(BuildContext context, {Color? color, bool bold = false}) =>
    Theme.of(context).textTheme.labelMedium!.copyWith(
      color: color ?? Theme.of(context).colorScheme.onSurface,
      fontWeight: bold ? FontWeight.bold : FontWeight.w600,
      height: 1.2,
    );

/// Lignes d'un menu : icône et libellé. [tapped] montre celle à toucher.
class ArtRows extends StatelessWidget {
  const ArtRows(this.rows, {super.key, required this.color, this.tapped});

  final List<(IconData, String)> rows;
  final Color color;
  final int? tapped;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, (icon, label)) in rows.indexed) ...[
        if (i > 0) const SizedBox(height: 6),
        _Paper(
          border: i == tapped ? color : null,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: _label(context))),
              if (i == tapped) Icon(Icons.touch_app, size: 18, color: color),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Liste d'interrupteurs, allumés ou éteints (dessin, rien ne se touche).
class ArtSwitches extends StatelessWidget {
  const ArtSwitches(this.rows, {super.key});

  final List<(IconData, String, Color, bool)> rows;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (icon, label, color, on)) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          _Paper(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Icon(icon, size: 18, color: on ? color : muted),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: _label(context))),
                Container(
                  width: 34,
                  height: 20,
                  padding: const EdgeInsets.all(3),
                  alignment: on
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(
                    color: on ? color : muted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const CircleAvatar(
                    radius: 7,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Choix côte à côte, dont un sélectionné.
class ArtChips extends StatelessWidget {
  const ArtChips(
    this.labels, {
    super.key,
    required this.color,
    this.selected = 0,
  });

  final List<String> labels;
  final Color color;
  final int selected;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, label) in labels.indexed)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: i == selected
                ? color
                : Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color),
          ),
          child: Text(
            label,
            style: _label(context, color: i == selected ? Colors.white : null),
          ),
        ),
    ],
  );
}

/// Icônes en tuiles, avec leur libellé dessous.
class ArtTiles extends StatelessWidget {
  const ArtTiles(this.items, {super.key});

  final List<(IconData, String, Color)> items;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (icon, label, color) in items)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              children: [
                _Paper(child: Icon(icon, color: color, size: 22)),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _label(context).copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// La barre d'onglets du bas de l'écran.
class ArtNavBar extends StatelessWidget {
  const ArtNavBar(this.items, {super.key, required this.selected});

  final List<(IconData, String, Color)> items;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return _Paper(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Row(
        children: [
          for (final (i, (icon, label, color)) in items.indexed)
            Expanded(
              child: Column(
                children: [
                  Icon(icon, size: 20, color: i == selected ? color : muted),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: _label(
                        context,
                        color: i == selected ? color : muted,
                      ).copyWith(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Un trait qui tient lieu de texte.
class _Bar extends StatelessWidget {
  const _Bar(this.color, {this.width, this.height = 7});

  final Color color;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );
}

/// Une page du mushaf stylisée. [verse] surligne un verset, [below] pose un
/// élément sous la page, [arrows] montre le glissement d'une page à l'autre.
class ArtPage extends StatelessWidget {
  const ArtPage({
    super.key,
    required this.color,
    this.verse = false,
    this.arrows = false,
    this.below,
  });

  final Color color;
  final bool verse;
  final bool arrows;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outline;
    Widget row(List<(int, bool)> parts) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          for (final (i, (flex, on)) in parts.indexed) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(flex: flex, child: _Bar(on && verse ? color : line)),
          ],
        ],
      ),
    );
    final page = SizedBox(
      width: 150,
      child: _Paper(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        // Le mushaf se lit de droite à gauche dans toutes les langues.
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              Center(child: _Bar(color, width: 44)),
              const SizedBox(height: 6),
              row([(1, false)]),
              row([(2, false), (3, true)]),
              row([(1, true)]),
              row([(3, true), (2, false)]),
              row([(1, false)]),
            ],
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (arrows) ...[
              Icon(Icons.swipe, color: color, size: 26),
              const SizedBox(width: 14),
            ],
            page,
            if (verse) ...[
              const SizedBox(width: 14),
              Icon(Icons.touch_app, color: color, size: 26),
            ],
          ],
        ),
        if (below != null) ...[const SizedBox(height: 10), below!],
      ],
    );
  }
}

/// La grande carte en dégradé d'une section, avec son anneau et son bouton.
class ArtHero extends StatelessWidget {
  const ArtHero({
    super.key,
    required this.color,
    required this.title,
    required this.button,
    this.icon = Icons.play_arrow,
    this.ratio,
  });

  final Color color;
  final String title;
  final String button;
  final IconData icon;
  final double? ratio;

  @override
  Widget build(BuildContext context) => HeroCard(
    colors: heroColors(color),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: HeroTexts(title: title)),
            if (ratio case final r?) ProgressRing(ratio: r, size: 46),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: heroColors(color).last),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  button,
                  textAlign: TextAlign.center,
                  style: _label(
                    context,
                    color: heroColors(color).last,
                    bold: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Sept jours de lecture à la suite, dont un en pause, et la flamme.
class ArtStreak extends StatelessWidget {
  const ArtStreak({super.key});

  @override
  Widget build(BuildContext context) {
    const color = SectionColors.streak;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_fire_department, color: color, size: 40),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 7; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: i == 4
                        ? Theme.of(context).colorScheme.surfaceContainer
                        : color,
                    child: Icon(
                      i == 4 ? Icons.pause : Icons.check,
                      size: 16,
                      color: i == 4 ? color : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// État d'un mot dans le dessin du tasmi3 ou de l'apprentissage.
enum ArtWord { ok, wrong, helped, hidden, plain }

/// Des mots stylisés, colorés selon leur état, avec un micro si [mic].
class ArtWords extends StatelessWidget {
  const ArtWords(
    this.words, {
    super.key,
    required this.color,
    this.mic = false,
    this.icon,
  });

  final List<ArtWord> words;
  final Color color;
  final bool mic;

  /// Icône au-dessus des mots (casque, vibration…).
  final IconData? icon;

  static Color _of(ArtWord w, BuildContext context) => switch (w) {
    ArtWord.ok => _green,
    ArtWord.wrong => _red,
    ArtWord.helped => _orange,
    _ => Theme.of(context).colorScheme.onSurfaceVariant,
  };

  @override
  Widget build(BuildContext context) {
    const widths = [34.0, 48.0, 26.0, 56.0, 40.0, 30.0, 52.0, 36.0];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 10),
        ],
        _Paper(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final (i, w) in words.indexed)
                  if (w == ArtWord.hidden)
                    Container(
                      width: widths[i % widths.length],
                      height: 12,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    )
                  else
                    _Bar(
                      _of(w, context),
                      width: widths[i % widths.length],
                      height: 12,
                    ),
              ],
            ),
          ),
        ),
        if (mic) ...[
          const SizedBox(height: 10),
          CircleAvatar(
            radius: 20,
            backgroundColor: color,
            child: const Icon(Icons.mic, color: Colors.white),
          ),
        ],
      ],
    );
  }
}

/// Le gros compteur rond des adhkar et du tasbih.
class ArtCounter extends StatelessWidget {
  const ArtCounter({
    super.key,
    required this.color,
    required this.count,
    required this.goal,
    this.vibrates = false,
  });

  final Color color;
  final int count;
  final int goal;
  final bool vibrates;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SizedBox.square(
        dimension: 84,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: count / goal,
              strokeWidth: 7,
              color: color,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            ),
            Center(
              child: Text(
                '$count / $goal',
                textDirection: TextDirection.ltr,
                style: _label(context, bold: true).copyWith(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 18),
      Icon(
        vibrates ? Icons.vibration : Icons.touch_app,
        color: color,
        size: 32,
      ),
    ],
  );
}

/// Un mois : jours jeûnés pleins, jours conseillés entourés.
class ArtCalendar extends StatelessWidget {
  const ArtCalendar({
    super.key,
    required this.color,
    required this.done,
    required this.suggested,
  });

  final Color color;
  final String done;
  final String suggested;

  @override
  Widget build(BuildContext context) {
    const full = {2, 5, 9, 12};
    const ring = {13, 14, 15, 16, 19};
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Paper(
          child: Column(
            children: [
              for (var w = 0; w < 3; w++)
                Row(
                  children: [
                    for (var d = 1; d <= 7; d++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: _day(context, w * 7 + d, full, ring),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 4,
          children: [
            _legend(context, done, filled: true),
            _legend(context, suggested, filled: false),
          ],
        ),
      ],
    );
  }

  Widget _day(BuildContext context, int n, Set<int> full, Set<int> ring) {
    final on = full.contains(n);
    return Container(
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? color : null,
        borderRadius: BorderRadius.circular(7),
        border: ring.contains(n) ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(
        '$n',
        style: _label(
          context,
          color: on ? Colors.white : null,
        ).copyWith(fontSize: 11),
      ),
    );
  }

  Widget _legend(BuildContext context, String label, {required bool filled}) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: filled ? color : null,
              border: Border.all(color: color, width: 1.5),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: _label(context).copyWith(fontSize: 11)),
        ],
      );
}

/// Un nombre réglable avec − et +.
class ArtStepper extends StatelessWidget {
  const ArtStepper({
    super.key,
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => _Paper(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    child: Row(
      children: [
        Icon(Icons.replay, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: _label(context))),
        Icon(Icons.remove_circle_outline, color: color),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '$value',
            style: _label(context, bold: true).copyWith(fontSize: 18),
          ),
        ),
        Icon(Icons.add_circle_outline, color: color),
      ],
    ),
  );
}

/// Le code d'invitation d'un cercle (un exemple), avec les membres autour.
class ArtCode extends StatelessWidget {
  const ArtCode({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ArtMembers(color: color, done: 0),
      const SizedBox(height: 10),
      _Paper(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Column(
          children: [
            Text(label, style: _label(context).copyWith(fontSize: 11)),
            Text(
              '● ● ● ● ● ●',
              textDirection: TextDirection.ltr,
              style: _label(context, color: color, bold: true),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Cinq membres d'un cercle, dont [done] ont coché la portion du jour.
class ArtMembers extends StatelessWidget {
  const ArtMembers({super.key, required this.color, required this.done});

  final Color color;
  final int done;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < 5; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Badge(
            isLabelVisible: i < done,
            backgroundColor: _green,
            label: const Icon(Icons.check, size: 10, color: Colors.white),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: color,
              child: const Icon(Icons.person, color: Colors.white, size: 20),
            ),
          ),
        ),
    ],
  );
}

/// Deux dessins l'un sous l'autre.
class ArtColumn extends StatelessWidget {
  const ArtColumn(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) const SizedBox(height: 12),
        c,
      ],
    ],
  );
}

/// Podium du quiz : or, argent, bronze.
class ArtPodium extends StatelessWidget {
  const ArtPodium({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final (n, h, c) in const [
        (2, 34.0, Color(0xFF94A3B8)),
        (1, 50.0, ImtidadColors.gold),
        (3, 24.0, Color(0xFFB45309)),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.emoji_events, color: c, size: 24),
              const SizedBox(height: 4),
              Container(
                width: 54,
                height: h,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                ),
                child: Text(
                  '$n',
                  style: _label(context, color: Colors.white, bold: true),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// La flèche de la qibla, dorée une fois alignée.
class ArtCompass extends StatelessWidget {
  const ArtCompass({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surfaceContainer,
          border: Border.all(color: ImtidadColors.gold, width: 3),
        ),
        child: const Icon(
          Icons.navigation,
          color: ImtidadColors.gold,
          size: 44,
        ),
      ),
      const SizedBox(height: 8),
      Text(label, textAlign: TextAlign.center, style: _label(context)),
    ],
  );
}

/// Une barre de progression avec son titre (niveau atteint, par exemple).
class ArtProgress extends StatelessWidget {
  const ArtProgress({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    required this.value,
  });

  final Color color;
  final IconData icon;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => _Paper(
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _label(context, bold: true)),
              const SizedBox(height: 8),
              MiniBar(value: value, color: color),
            ],
          ),
        ),
      ],
    ),
  );
}
