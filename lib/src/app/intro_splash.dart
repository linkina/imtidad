import 'package:material_ui/material_ui.dart';

/// Ouverture de l'app : page toute verte (le fond du logo), le logo
/// apparaît petit au centre et grandit doucement jusqu'à presque toute la
/// largeur, puis la page s'efface sur l'app. Une seule fois par lancement.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});

  final Widget child;

  /// Faux dans les tests qui n'ont pas besoin de l'animation.
  static bool enabled = true;

  /// Déjà jouée pendant ce lancement (pas après une restauration, par
  /// exemple, qui reconstruit l'app).
  static bool _played = false;

  static const total = Duration(milliseconds: 4200);

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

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

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    // Le logo grandit de 25 % à 100 % de sa taille (0 à 1,5 s), apparaît
    // en fondu au début, reste affiché, puis toute la page s'efface
    // (3,8 à 4,2 s).
    final grow = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.36, curve: Curves.easeOutCubic),
    );
    final appear = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.1, curve: Curves.easeOut),
    );
    final leave = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.9, 1, curve: Curves.easeIn),
    );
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
                      return Opacity(
                        opacity: appear.value,
                        child: Transform.scale(
                          scale: 0.25 + 0.75 * grow.value,
                          child: Image.asset(
                            'assets/images/logo_gold.png',
                            width: width,
                            filterQuality: FilterQuality.high,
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
}
