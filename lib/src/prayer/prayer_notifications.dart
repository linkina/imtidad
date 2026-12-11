import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'prayer_settings.dart';
import 'prayer_times.dart';

/// Notifications de prière programmées sur le téléphone (Android).
/// Rien sur le web.
class PrayerNotifications {
  PrayerNotifications._();

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Partagé avec les autres rappels (jeûne…), qui utilisent d'autres
  /// numéros de notification.
  static FlutterLocalNotificationsPlugin get plugin => _plugin;
  static bool _ready = false;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() async {
    if (!supported || _ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get android => _android;

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Demande les autorisations (notifications et alarmes exactes).
  static Future<void> requestPermissions() async {
    if (!supported) return;
    await init();
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
  }

  /// Reprogramme les notifications des 7 prochains jours.
  /// [titleFor] donne le texte de la notification (« Dhuhr — 12:29 »…).
  static Future<void> reschedule(
    PrayerSettings settings,
    String Function(PrayerName prayer, tz.TZDateTime time) titleFor,
    String body,
  ) async {
    if (!supported) return;
    await init();
    // Seulement les notifications de prière (numéros 0 à 69).
    for (var id = 0; id < 70; id++) {
      await _plugin.cancel(id: id);
    }
    final city = settings.city;
    if (city == null) return;
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    final now = DateTime.now();
    final today = todayIn(city, now);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'prayers',
        'Prières',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    for (var d = 0; d < 7; d++) {
      final day = computeWithSettings(
        city,
        today.add(Duration(days: d)),
        settings,
      );
      for (final p in PrayerName.values) {
        if (!settings.notifies(p)) continue;
        final t = day[p];
        if (!t.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: d * 10 + p.index,
          scheduledDate: t,
          notificationDetails: details,
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          title: titleFor(p, t),
          body: body,
        );
      }
    }
  }
}
