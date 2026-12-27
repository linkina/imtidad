import 'dart:async';
import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import 'city_picker_screen.dart';
import 'prayer_settings.dart';

/// Direction de la qibla (degrés depuis le nord, sens horaire).
double qiblaBearing(double lat, double lon) =>
    Qibla.qibla(Coordinates(lat, lon));

/// Cap du téléphone (degrés depuis le nord magnétique), calculé à partir
/// de l'accéléromètre et du magnétomètre, téléphone à plat ou incliné.
double? headingFrom(List<double> a, List<double> m) {
  // Est = m × a ; Nord = a × Est (comme getRotationMatrix d'Android).
  final ex = m[1] * a[2] - m[2] * a[1];
  final ey = m[2] * a[0] - m[0] * a[2];
  final ez = m[0] * a[1] - m[1] * a[0];
  final normE = math.sqrt(ex * ex + ey * ey + ez * ez);
  final normA = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
  if (normE < 0.1 || normA < 0.1) return null;
  final hx = ex / normE, hy = ey / normE, hz = ez / normE;
  final ax = a[0] / normA, az = a[2] / normA;
  // Composante « nord » de l'axe Y du téléphone.
  final my = az * hx - ax * hz;
  final deg = math.atan2(hy, my) * 180 / math.pi;
  return (deg + 360) % 360;
}

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  StreamSubscription<AccelerometerEvent>? _acc;
  StreamSubscription<MagnetometerEvent>? _mag;
  List<double>? _a, _m;
  double? _heading;
  bool _noSensor = kIsWeb;

  @override
  void initState() {
    super.initState();
    if (_noSensor) return;
    try {
      _acc = accelerometerEventStream().listen(
        (e) => _update(a: [e.x, e.y, e.z]),
        onError: (_) => setState(() => _noSensor = true),
      );
      _mag = magnetometerEventStream().listen(
        (e) => _update(m: [e.x, e.y, e.z]),
        onError: (_) => setState(() => _noSensor = true),
      );
    } catch (_) {
      _noSensor = true;
    }
  }

  void _update({List<double>? a, List<double>? m}) {
    _a = a ?? _a;
    _m = m ?? _m;
    if (_a == null || _m == null) return;
    final h = headingFrom(_a!, _m!);
    if (h == null) return;
    // Lissage simple pour éviter que l'aiguille tremble.
    final prev = _heading;
    setState(() {
      if (prev == null) {
        _heading = h;
      } else {
        final diff = (h - prev + 540) % 360 - 180;
        _heading = (prev + diff * 0.2 + 360) % 360;
      }
    });
  }

  @override
  void dispose() {
    _acc?.cancel();
    _mag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.qibla, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qibla)),
      body: ListenableBuilder(
        listenable: prayerSettings,
        builder: (context, _) {
          final city = prayerSettings.city;
          if (city == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.cityNone),
                    const SizedBox(height: 12),
                    const LocateButton(),
                  ],
                ),
              ),
            );
          }
          final bearing = qiblaBearing(city.latitude, city.longitude);
          final heading = _heading;
          // Rotation du cadran : le nord du cadran suit le nord réel.
          final dialTurn = heading == null ? 0.0 : -heading / 360;
          final aligned =
              heading != null &&
              ((bearing - heading + 540) % 360 - 180).abs() < 5;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                l10n.qiblaDirection(bearing.round()),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              Text(city.label(lang), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              AspectRatio(
                aspectRatio: 1,
                child: AnimatedRotation(
                  turns: dialTurn,
                  duration: const Duration(milliseconds: 200),
                  child: CustomPaint(
                    painter: _DialPainter(
                      bearing: bearing,
                      color: theme.colorScheme.onSurface,
                      aligned: aligned,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _noSensor || heading == null
                    ? l10n.qiblaNoSensor
                    : (aligned ? l10n.qiblaAligned : l10n.qiblaHelp),
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.bearing,
    required this.color,
    required this.aligned,
  });

  final double bearing;
  final Color color;
  final bool aligned;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 8;
    final ring = Paint()
      ..color = ImtidadColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(c, r, ring);
    final tick = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    for (var d = 0; d < 360; d += 30) {
      final a = d * math.pi / 180;
      final dir = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(c + dir * (r - 12), c + dir * r, tick);
    }
    // N en haut du cadran.
    final tp = TextPainter(
      text: TextSpan(
        text: 'N',
        style: TextStyle(
          color: color,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c + Offset(-tp.width / 2, -r + 16));
    // Flèche de la qibla.
    final a = bearing * math.pi / 180;
    final dir = Offset(math.sin(a), -math.cos(a));
    final arrow = Paint()
      ..color = aligned ? ImtidadColors.gold : StyleColors.accentDark
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, c + dir * (r - 30), arrow);
    canvas.drawCircle(
      c + dir * (r - 30),
      14,
      Paint()..color = aligned ? ImtidadColors.gold : StyleColors.accentDark,
    );
    canvas.drawCircle(c, 8, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.bearing != bearing || old.aligned != aligned || old.color != color;
}
