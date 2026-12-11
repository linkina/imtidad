import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../hifz/hifz_notifications.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import 'wird_store.dart';

/// Heures des rappels « série en danger » des [days] prochains jours :
/// aujourd'hui seulement si l'objectif n'est pas encore atteint et que
/// l'heure n'est pas passée.
List<tz.TZDateTime> streakReminderTimes(
  WirdStore store,
  tz.Location location,
  DateTime now, {
  int days = 7,
}) {
  if (!store.remindStreak) return const [];
  final n = tz.TZDateTime.from(now, location);
  final m = store.streakMinutes;
  return [
    for (var d = 0; d < days; d++)
      tz.TZDateTime(location, n.year, n.month, n.day + d, m ~/ 60, m % 60),
  ].where((t) {
    if (!t.isAfter(n)) return false;
    final today = t.day == n.day && t.month == n.month && t.year == n.year;
    return !(today && store.reachedOn(DateTime(n.year, n.month, n.day)));
  }).toList();
}

/// Rappel quotidien du wird (numéro 1101) et rappels « série en danger »
/// (1102 à 1108).
abstract final class WirdNotifications {
  static const _daily = 1101;
  static const _streakFirst = 1102;
  static const _streakCount = 7;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'wird',
      'Wird',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> reschedule(
    WirdStore store,
    PrayerSettings prayers, {
    required String dailyTitle,
    required String dailyBody,
    required String streakTitle,
    required String streakBody,
  }) async {
    if (!PrayerNotifications.supported) return;
    await PrayerNotifications.init();
    final plugin = PrayerNotifications.plugin;
    await plugin.cancel(id: _daily);
    for (var i = 0; i < _streakCount; i++) {
      await plugin.cancel(id: _streakFirst + i);
    }
    final city = prayers.city;
    final location = city == null ? tz.local : tz.getLocation(city.timezone);
    final now = DateTime.now();
    if (store.remind) {
      await plugin.zonedSchedule(
        id: _daily,
        scheduledDate: HifzNotifications.nextTime(
          location,
          store.remindMinutes,
          now,
        ),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        title: dailyTitle,
        body: dailyBody,
      );
    }
    final times = streakReminderTimes(store, location, now);
    for (var i = 0; i < times.length && i < _streakCount; i++) {
      await plugin.zonedSchedule(
        id: _streakFirst + i,
        scheduledDate: times[i],
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: streakTitle,
        body: streakBody,
      );
    }
  }
}
