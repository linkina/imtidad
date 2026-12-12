import 'package:home_widget/home_widget.dart';
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';

/// Données du widget d'écran d'accueil (Android).
class WidgetData {
  const WidgetData({
    required this.hijri,
    required this.prayers,
    required this.noPrayer,
    required this.wird,
    required this.wirdPercent,
  });

  final String hijri;

  /// Prochaines prières : (heure, texte affiché).
  final List<(DateTime, String)> prayers;

  /// Texte quand aucune prière n'est connue (pas de ville).
  final String noPrayer;
  final String wird;
  final int wirdPercent;

  /// Format lu par le widget : « heure en ms|texte » séparés par « ; ».
  String get encodedPrayers => [
    for (final (t, label) in prayers)
      '${t.millisecondsSinceEpoch}|${label.replaceAll(';', ',')}',
  ].join(';');
}

/// Prochaines prières (hors lever du soleil) des [days] prochains jours.
List<(tz.TZDateTime, PrayerName)> upcomingPrayers(
  PrayerSettings settings,
  DateTime now, {
  int days = 3,
}) {
  final city = settings.city;
  if (city == null) return const [];
  final today = todayIn(city, now);
  return [
    for (var d = 0; d < days; d++)
      for (final p in PrayerName.values)
        if (p != PrayerName.sunrise)
          () {
            final t = computeWithSettings(
              city,
              today.add(Duration(days: d)),
              settings,
            )[p];
            return (t, p);
          }(),
  ].where((e) => e.$1.isAfter(now)).toList();
}

abstract final class HomeWidgetSync {
  static const _provider = 'com.imtidad.app.ImtidadWidgetProvider';
  static String? _last;

  static Future<void> update(WidgetData data) async {
    if (!PrayerNotifications.supported) return;
    final key = [
      data.hijri,
      data.encodedPrayers,
      data.noPrayer,
      data.wird,
      data.wirdPercent,
    ].join('\n');
    if (key == _last) return;
    _last = key;
    await HomeWidget.saveWidgetData<String>('hijri', data.hijri);
    await HomeWidget.saveWidgetData<String>('prayers', data.encodedPrayers);
    await HomeWidget.saveWidgetData<String>('no_prayer', data.noPrayer);
    await HomeWidget.saveWidgetData<String>('wird', data.wird);
    await HomeWidget.saveWidgetData<String>('wird_pct', '${data.wirdPercent}');
    await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
  }
}
