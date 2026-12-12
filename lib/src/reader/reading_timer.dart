import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../wird/wird_store.dart';

/// Compte le temps de lecture tant que l'écran est ouvert, au premier plan,
/// et touché dans les 3 dernières minutes. Le temps est ajouté au journal
/// du wird toutes les 30 secondes et à la fermeture.
class ReadingTimeTracker extends StatefulWidget {
  const ReadingTimeTracker({super.key, required this.child, this.session});

  final Widget child;

  /// Durée de la séance (affichage).
  final ValueNotifier<Duration>? session;

  static const idleLimit = Duration(minutes: 3);
  static const tick = Duration(seconds: 1);

  @override
  State<ReadingTimeTracker> createState() => _ReadingTimeTrackerState();
}

class _ReadingTimeTrackerState extends State<ReadingTimeTracker>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime _lastTouch = DateTime.now();
  bool _foreground = true;
  Duration _pending = Duration.zero;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(ReadingTimeTracker.tick, (_) => _onTick());
  }

  void _onTick() {
    if (!_foreground) return;
    if (DateTime.now().difference(_lastTouch) > ReadingTimeTracker.idleLimit) {
      return;
    }
    _pending += ReadingTimeTracker.tick;
    final s = widget.session;
    if (s != null) s.value += ReadingTimeTracker.tick;
    if (++_ticks % 30 == 0) _flush();
  }

  void _flush() {
    final d = _pending;
    _pending = Duration.zero;
    wirdStore.addReadingTime(d);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _flush();
    if (_foreground) _lastTouch = DateTime.now();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _flush();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _lastTouch = DateTime.now(),
    child: widget.child,
  );
}

/// « 1 h 05 » ou « 12:34 » (minutes:secondes).
String formatSession(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0
      ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
      : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
