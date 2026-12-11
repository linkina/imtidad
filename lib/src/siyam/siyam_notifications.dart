import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import 'siyam_store.dart';

/// Un rappel de jeûne à programmer.
class FastReminder {
  const FastReminder(this.time, this.fastDay, this.kind, {required this.eve});

  final tz.TZDateTime time;
  final DateTime fastDay;
  final FastKind kind;

  /// Rappel de la veille au soir (sinon : avant le Fajr).
  final bool eve;
}

/// Heure du rappel de la veille.
const eveHour = 21;

/// Minutes avant le Fajr pour le rappel du suhour.
const suhoorMinutesBeforeFajr = 45;

/// Rappels des [days] prochains jours, d'après les choix de l'utilisateur
/// et les heures de prière de sa ville.
List<FastReminder> planFastReminders(
  SiyamStore store,
  PrayerSettings prayers,
  int hijriAdjust,
  DateTime now, {
  int days = 14,
}) {
  final city = prayers.city;
  if (city == null) return const [];
  if (!store.remindMondayThursday && !store.remindWhiteDays) return const [];
  final location = tz.getLocation(city.timezone);
  final today = todayIn(city, now);
  final time = store.reminderTime;
  final result = <FastReminder>[];
  for (var d = 0; d <= days; d++) {
    final day = DateTime(today.year, today.month, today.day + d);
    final h = hijriOf(day, hijriAdjust);
    if (h.hMonth == 9) continue; // Ramadan : pas de rappel volontaire.
    final FastKind kind;
    if (store.remindWhiteDays && isWhiteDay(h)) {
      kind = FastKind.bid;
    } else if (store.remindMondayThursday && isMondayOrThursday(day)) {
      kind = FastKind.mondayThursday;
    } else {
      continue;
    }
    if (time != ReminderTime.suhoor) {
      final t = tz.TZDateTime(
        location,
        day.year,
        day.month,
        day.day - 1,
        eveHour,
      );
      if (t.isAfter(now)) {
        result.add(FastReminder(t, day, kind, eve: true));
      }
    }
    if (time != ReminderTime.eve) {
      final fajr = computeWithSettings(city, day, prayers)[PrayerName.fajr];
      final t = fajr.subtract(const Duration(minutes: suhoorMinutesBeforeFajr));
      if (t.isAfter(now)) {
        result.add(FastReminder(t, day, kind, eve: false));
      }
    }
  }
  return result;
}

/// Notifications des rappels de jeûne (Android), numéros 1000 à 1099.
abstract final class SiyamNotifications {
  static const _firstId = 1000;
  static const _count = 100;

  static Future<void> reschedule(
    SiyamStore store,
    PrayerSettings prayers,
    int hijriAdjust,
    String Function(FastReminder r) titleFor,
    String Function(FastReminder r) bodyFor,
  ) async {
    if (!PrayerNotifications.supported) return;
    await PrayerNotifications.init();
    final plugin = PrayerNotifications.plugin;
    for (var i = 0; i < _count; i++) {
      await plugin.cancel(id: _firstId + i);
    }
    final reminders = planFastReminders(
      store,
      prayers,
      hijriAdjust,
      DateTime.now(),
    );
    final exact =
        await PrayerNotifications.android?.canScheduleExactNotifications() ??
        false;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'fasting',
        'Jeûne',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    for (var i = 0; i < reminders.length && i < _count; i++) {
      final r = reminders[i];
      await plugin.zonedSchedule(
        id: _firstId + i,
        scheduledDate: r.time,
        notificationDetails: details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: titleFor(r),
        body: bodyFor(r),
      );
    }
  }
}
