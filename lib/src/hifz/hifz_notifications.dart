import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import 'hifz_store.dart';

/// Rappel quotidien de révision du hifz (Android), numéro 1100.
abstract final class HifzNotifications {
  static const _id = 1100;

  /// Prochaine heure du rappel, dans le fuseau de la ville choisie.
  static tz.TZDateTime nextTime(
    tz.Location location,
    int minutes,
    DateTime now,
  ) {
    final n = tz.TZDateTime.from(now, location);
    var t = tz.TZDateTime(
      location,
      n.year,
      n.month,
      n.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!t.isAfter(n)) t = t.add(const Duration(days: 1));
    return t;
  }

  static Future<void> reschedule(
    HifzStore store,
    PrayerSettings prayers, {
    required String title,
    required String body,
  }) async {
    if (!PrayerNotifications.supported) return;
    await PrayerNotifications.init();
    final plugin = PrayerNotifications.plugin;
    await plugin.cancel(id: _id);
    if (!store.reminder) return;
    final city = prayers.city;
    final location = city == null ? tz.local : tz.getLocation(city.timezone);
    await plugin.zonedSchedule(
      id: _id,
      scheduledDate: nextTime(location, store.reminderMinutes, DateTime.now()),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'hifz',
          'Hifz',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      title: title,
      body: body,
    );
  }
}
