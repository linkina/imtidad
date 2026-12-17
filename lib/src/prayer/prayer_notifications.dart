import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../reminders/sounds.dart';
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
  static bool _asked = false;

  /// Dernière erreur de programmation (affichée dans Notifications).
  static String? lastError;

  /// Notifications programmées lors du dernier calcul.
  static int lastScheduled = 0;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() async {
    if (!supported || _ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) {
        // « Arrêter » coupe seulement l'adhan, sans ouvrir l'app.
        if (r.actionId == stopAction) return;
        final uri = notificationUri(r.payload);
        if (uri != null) _taps.add(uri);
      },
    );
    _ready = true;
  }

  static final _taps = StreamController<Uri>.broadcast();

  /// Notification touchée pendant que l'app tourne : l'adresse de son
  /// contenu (imtidad://…).
  static Stream<Uri> get taps => _taps.stream;

  static bool _launchRead = false;

  /// Notification qui a lancé l'app (une seule fois par lancement).
  static Future<Uri?> launchUri() async {
    if (!supported || _launchRead) return null;
    _launchRead = true;
    try {
      await init();
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d == null || !d.didNotificationLaunchApp) return null;
      return notificationUri(d.notificationResponse?.payload);
    } catch (_) {
      // Sans notifications disponibles, l'app s'ouvre normalement.
      return null;
    }
  }

  /// Adresse d'ouverture d'une notification de prière.
  static const prayerPayload = 'imtidad://home';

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

  /// État pour l'écran Notifications : autorisation, alarmes exactes,
  /// notifications en attente.
  static Future<NotificationStatus> status() async {
    await init();
    return NotificationStatus(
      enabled: await _android?.areNotificationsEnabled(),
      exact: await _android?.canScheduleExactNotifications(),
      pending: (await _plugin.pendingNotificationRequests()).length,
    );
  }

  static const _testDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayers',
      'Prières',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Notification de test, tout de suite.
  static Future<void> showTest(String title, String body) async {
    await init();
    await _plugin.show(
      id: 1999,
      title: title,
      body: body,
      notificationDetails: _testDetails,
    );
  }

  /// Notification de test programmée dans une minute, comme une vraie
  /// prière : avec le son du Dhuhr et le bouton « Arrêter », pour essayer
  /// téléphone verrouillé.
  static Future<void> scheduleTest(
    String title,
    String body, {
    PrayerSettings? settings,
    String? stopLabel,
  }) async {
    await init();
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: 1998,
      scheduledDate: tz.TZDateTime.now(tz.UTC).add(const Duration(minutes: 1)),
      notificationDetails: settings == null
          ? _testDetails
          : NotificationDetails(
              android: soundDetails(
                channel: 'prayer',
                channelName: 'Prières',
                raw: settings.soundFile(PrayerName.dhuhr),
                silent: settings.sound(PrayerName.dhuhr) == PrayerSound.silent,
                stopLabel: stopLabel,
              ),
            ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  /// Reprogramme les notifications des 7 prochains jours.
  /// [titleFor] donne le texte de la notification (« Dhuhr — 12:29 »…).
  static Future<void> reschedule(
    PrayerSettings settings,
    String Function(PrayerName prayer, tz.TZDateTime time) titleFor,
    String body, {
    String? stopLabel,
  }) async {
    if (!supported) return;
    await init();
    // Seulement les notifications de prière (numéros 0 à 69).
    for (var id = 0; id < 70; id++) {
      await _plugin.cancel(id: id);
    }
    final city = settings.city;
    if (city == null) return;
    // Android 13+ : sans autorisation, rien ne s'affiche. On la redemande
    // une fois par lancement si des prières sont cochées.
    if (!_asked &&
        PrayerName.values.any(settings.notifies) &&
        await _android?.areNotificationsEnabled() == false) {
      _asked = true;
      await _android?.requestNotificationsPermission();
    }
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    lastScheduled = 0;
    final now = DateTime.now();
    final today = todayIn(city, now);
    NotificationDetails details(PrayerName p) => NotificationDetails(
      android: soundDetails(
        channel: 'prayer',
        channelName: 'Prières',
        raw: settings.soundFile(p),
        silent: settings.sound(p) == PrayerSound.silent,
        stopLabel: stopLabel,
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
          notificationDetails: details(p),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          title: titleFor(p, t),
          body: body,
          payload: prayerPayload,
        );
        lastScheduled++;
      }
    }
  }
}

class NotificationStatus {
  const NotificationStatus({this.enabled, this.exact, this.pending = 0});

  /// Notifications autorisées pour l'app (null si inconnu).
  final bool? enabled;

  /// Alarmes exactes autorisées (null si inconnu).
  final bool? exact;

  /// Notifications programmées en attente.
  final int pending;
}

/// Adresse du contenu d'une notification, ou null si elle n'en a pas.
Uri? notificationUri(String? payload) {
  if (payload == null || payload.isEmpty) return null;
  final uri = Uri.tryParse(payload);
  return uri != null && uri.scheme == 'imtidad' ? uri : null;
}
