import 'package:material_ui/material_ui.dart';

/// Ouverture de l'app : page toute verte (le fond du logo), puis le logo
/// s'écrit en trois temps : le nom apparaît de droite à gauche, le trait se
/// dessine depuis le rond vers la gauche, puis les trois points arrivent un
/// par un en fondu. La page s'efface ensuite sur l'app. Une seule fois par
/// lancement.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});

  final Widget child;

  /// Faux dans les tests qui n'ont pas besoin de l'animation.
  static bool enabled = true;

  /// Déjà jouée pendant ce lancement (pas après une restauration, par
  /// exemple, qui reconstruit l'app).
  static bool _played = false;

  static const total = Duration(milliseconds: 4600);

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

/// Morceaux de l'image `logo_gold.png` (1600 × 926 px), en fraction de sa
/// taille : le nom en haut, le trait et son rond en bas à droite, les trois
/// points en bas à gauche (dans l'ordre où ils apparaissent, de droite à
/// gauche).
const _nameRect = Rect.fromLTRB(0, 0, 1, 720 / 926);
const _lineRect = Rect.fromLTRB(290 / 1600, 720 / 926, 1, 1);
const _dotRects = [
  Rect.fromLTRB(195 / 1600, 720 / 926, 265 / 1600, 1),
  Rect.fromLTRB(114 / 1600, 720 / 926, 184 / 1600, 1),
  Rect.fromLTRB(32 / 1600, 720 / 926, 102 / 1600, 1),
];

/// Bords du trait (rond compris), en fraction de la largeur.
const _lineLeft = 303 / 1600;
const _lineRight = 1534 / 1600;

class _IntroSplashState extends State<IntroSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late bool _show;

  @override
  void initState() {
    super.initState();
    _show = IntroSplash.enabled && !IntroSplash._played;
    IntroSplash._played = true;
    _c = AnimationController(vsync: this, duration: IntroSplash.total);
    if (_show) {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _show = false);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _step(double from, double to, [Curve c = Curves.easeOut]) =>
      CurvedAnimation(
        parent: _c,
        curve: Interval(from, to, curve: c),
      );

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    // Sur 4,6 s : le logo grossit très légèrement pendant tout le dessin ;
    // le nom s'écrit (0,15 à 1,5 s), le trait se dessine (1,5 à 2,55 s),
    // les points arrivent un par un (2,55 à 3,4 s), le tout reste affiché,
    // puis la page s'efface (4,15 à 4,6 s).
    final grow = _step(0, 0.75, Curves.easeOutCubic);
    final name = _step(0.03, 0.33, Curves.easeInOut);
    final line = _step(0.33, 0.55, Curves.easeInOutCubic);
    final dots = [_step(0.55, 0.62), _step(0.61, 0.68), _step(0.67, 0.74)];
    final leave = _step(0.9, 1, Curves.easeIn);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => IgnorePointer(
            ignoring: leave.value > 0.5,
            child: Opacity(
              opacity: 1 - leave.value,
              child: DecoratedBox(
                key: const ValueKey('intro-splash'),
                decoration: const BoxDecoration(
                  // Même dégradé que le fond du logo.
                  gradient: RadialGradient(
                    center: Alignment(0, -0.2),
                    radius: 1.2,
                    colors: [
                      Color(0xFF127A62),
                      Color(0xFF0B5D4B),
                      Color(0xFF08473A),
                    ],
                    stops: [0, 0.7, 1],
                  ),
                ),
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final width = (box.maxWidth * 0.86).clamp(0.0, 520.0);
                      return Transform.scale(
                        scale: 0.9 + 0.1 * grow.value,
                        child: SizedBox(
                          width: width,
                          child: AspectRatio(
                            aspectRatio: 1600 / 926,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // Le nom s'écrit de droite à gauche.
                                _piece(
                                  'intro-name',
                                  _nameRect,
                                  name.value,
                                  wipe: (from: 0, to: 1),
                                ),
                                // Le trait part du rond, à droite.
                                _piece(
                                  'intro-line',
                                  _lineRect,
                                  line.value,
                                  wipe: (
                                    from: 1 - _lineRight,
                                    to: 1 - _lineLeft,
                                  ),
                                ),
                                for (var i = 0; i < 3; i++)
                                  _piece(
                                    'intro-dot-$i',
                                    _dotRects[i],
                                    dots[i].value,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Une partie du logo, découpée dans l'image entière. [t] va de 0
  /// (invisible) à 1 (entière). Avec [wipe], elle se dévoile de droite à
  /// gauche entre ces deux positions (mesurées depuis le bord droit), avec
  /// un bord fondu ; sinon elle apparaît en fondu en gonflant un peu.
  Widget _piece(
    String key,
    Rect area,
    double t, {
    ({double from, double to})? wipe,
  }) {
    Widget img = ClipRect(
      clipper: _FractionClipper(area),
      child: Image.asset(
        'assets/images/logo_gold.png',
        fit: BoxFit.fill,
        filterQuality: FilterQuality.high,
      ),
    );
    if (wipe != null) {
      const soft = 0.06;
      final edge = wipe.from + (wipe.to - wipe.from + soft) * t;
      img = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: const [
            Colors.white,
            Colors.white,
            Colors.transparent,
            Colors.transparent,
          ],
          stops: [0, (edge - soft).clamp(0.0, 1.0), edge.clamp(0.0, 1.0), 1],
        ).createShader(bounds),
        child: img,
      );
    } else {
      final c = area.center;
      img = Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.6 + 0.4 * Curves.easeOutBack.transform(t),
          alignment: Alignment(c.dx * 2 - 1, c.dy * 2 - 1),
          child: img,
        ),
      );
    }
    return KeyedSubtree(
      key: ValueKey(key),
      child: Visibility(visible: t > 0, maintainState: true, child: img),
    );
  }
}

class _FractionClipper extends CustomClipper<Rect> {
  const _FractionClipper(this.area);

  final Rect area;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    area.left * size.width,
    area.top * size.height,
    area.right * size.width,
    area.bottom * size.height,
  );

  @override
  bool shouldReclip(_FractionClipper old) => old.area != area;
}
