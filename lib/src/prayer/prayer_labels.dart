import 'package:adhan_dart/adhan_dart.dart';

import '../../l10n/gen/app_localizations.dart';
import 'prayer_settings.dart';

String prayerLabel(AppLocalizations l10n, PrayerName p) => switch (p) {
  PrayerName.fajr => l10n.prayerFajr,
  PrayerName.sunrise => l10n.prayerSunrise,
  PrayerName.dhuhr => l10n.prayerDhuhr,
  PrayerName.asr => l10n.prayerAsr,
  PrayerName.maghrib => l10n.prayerMaghrib,
  PrayerName.isha => l10n.prayerIsha,
};

String methodLabel(AppLocalizations l10n, CalculationMethod m) =>
    m == CalculationMethod.morocco ? l10n.methodMorocco : m.displayName;

/// Heure au format 24 h (05:51).
String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Durée restante : « 2 h 05 » ou « 12 min ».
String remaining(AppLocalizations l10n, Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0
      ? l10n.durationHM(h, m.toString().padLeft(2, '0'))
      : l10n.durationM(m < 1 ? 1 : m);
}
