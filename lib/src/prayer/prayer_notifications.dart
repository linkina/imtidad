import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../reminders/sounds.dart';
import 'iphone_alarms.dart';
import 'prayer_settings.dart';
import 'prayer_times.dart';

/// Notifications de prière programmées sur le téléphone (Android, iPhone).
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
      isIphone || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  /// iPhone : pas d'adhan joué par l'app, ni de réglages de batterie ou
  /// d'alarmes exactes (iOS livre toujours à l'heure).
  static bool get isIphone =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static final _iphone = IphoneAlarms(_plugin);

  static Future<void> init() async {
    if (!supported || _ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // L'autorisation est demandée plus tard, quand on active un rappel.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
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

  /// Prières et rappels programmés par l'app (Kotlin : AdhanAlarms) : elle
  /// joue l'adhan elle-même et n'affiche pas une notification périmée.
  static const _alarms = MethodChannel('imtidad/adhan');

  /// Numéro de la notification d'essai (celui des prières va de 0 à 69).
  static const _testId = 98;

  /// Programme [entries] à la place des notifications numérotées de [from]
  /// à [to].
  static Future<void> replaceAlarms(
    int from,
    int to,
    List<Map<String, Object>> entries,
  ) async {
    if (isIphone) return _iphone.replace(from, to, entries);
    await _alarms.invokeMethod<void>('replace', {
      'from': from,
      'to': to,
      'entries': entries,
    });
    // Celles qu'une ancienne version avait programmées avec le plugin.
    for (final r in await _plugin.pendingNotificationRequests()) {
      if (r.id >= from && r.id <= to) await _plugin.cancel(id: r.id);
    }
  }

  /// Heure prévue de la dernière notification que le téléphone a livrée en
  /// retard, ou null.
  static Future<DateTime?> lastLate() async {
    if (isIphone) return null;
    final ms = await _alarms.invokeMethod<int>('lastLate') ?? 0;
    return ms == 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Notification de prière : l'adhan joué par l'app, ou une notification
  /// simple.
  static Map<String, Object> prayerEntry({
    required int id,
    required DateTime at,
    required String? raw,
    required bool silent,
    required String title,
    required String body,
    required String stopLabel,
  }) => !silent && isAdhanFile(raw)
      ? {
          'id': id,
          'at': at.millisecondsSinceEpoch,
          'raw': raw!,
          'title': title,
          'body': body,
          'stopLabel': stopLabel,
          'channelName': 'Prières · ${voiceNameOr(raw)}',
          'payload': prayerPayload,
        }
      : noticeEntry(
          id: id,
          at: at,
          channel: 'prayer',
          channelName: 'Prières',
          raw: raw,
          silent: silent,
          title: title,
          body: body,
          payload: prayerPayload,
          stopLabel: stopLabel,
        );

  /// Notification simple, sur le même canal que [soundDetails].
  static Map<String, Object> noticeEntry({
    required int id,
    required DateTime at,
    required String channel,
    required String channelName,
    required String? raw,
    required bool silent,
    required String title,
    required String body,
    required String payload,
    String stopLabel = '',
  }) {
    final details = soundDetails(
      channel: channel,
      channelName: channelName,
      raw: raw,
      silent: silent,
    );
    return {
      'id': id,
      'at': at.millisecondsSinceEpoch,
      'raw': raw ?? '',
      'title': title,
      'body': body,
      'stopLabel': stopLabel,
      'channelName': details.channelName,
      'notice': true,
      'channel': details.channelId,
      'silent': silent,
      'payload': payload,
    };
  }

  static Future<int> _alarmCount() async {
    try {
      return await _alarms.invokeMethod<int>('count') ?? 0;
    } catch (_) {
      return 0;
    }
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
    await _requestNotifications();
    await _android?.requestExactAlarmsPermission();
  }

  static IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  static Future<void> _requestNotifications() async {
    await _android?.requestNotificationsPermission();
    await _ios?.requestPermissions(alert: true, sound: true, badge: true);
  }

  static Future<bool?> _enabled() async {
    if (isIphone) return (await _ios?.checkPermissions())?.isEnabled;
    return _android?.areNotificationsEnabled();
  }

  /// État pour l'écran Notifications : autorisation, alarmes exactes,
  /// notifications en attente.
  static Future<NotificationStatus> status() async {
    await init();
    return NotificationStatus(
      enabled: await _enabled(),
      exact: await _android?.canScheduleExactNotifications(),
      pending:
          (await _plugin.pendingNotificationRequests()).length +
          await _alarmCount(),
    );
  }

  static const _testDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayers',
      'Prières',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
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
    required PrayerSettings settings,
    required String stopLabel,
  }) async {
    await init();
    await replaceAlarms(_testId, _testId, [
      prayerEntry(
        id: _testId,
        at: DateTime.now().add(const Duration(minutes: 1)),
        raw: settings.soundFile(PrayerName.dhuhr),
        silent: settings.sound(PrayerName.dhuhr) == PrayerSound.silent,
        title: title,
        body: body,
        stopLabel: stopLabel,
      ),
    ]);
  }

  /// Reprogramme les notifications des 7 prochains jours.
  /// [titleFor] donne le texte de la notification (« Dhuhr — 12:29 »…).
  static Future<void> reschedule(
    PrayerSettings settings,
    String Function(PrayerName prayer, tz.TZDateTime time) titleFor,
    String body, {
    required String stopLabel,
  }) async {
    if (!supported) return;
    await init();
    final city = settings.city;
    if (city == null) {
      await replaceAlarms(0, 69, const []);
      return;
    }
    // iPhone et Android 13+ : sans autorisation, rien ne s'affiche. On la redemande
    // une fois par lancement si des prières sont cochées.
    if (!_asked &&
        PrayerName.values.any(settings.notifies) &&
        await _enabled() == false) {
      _asked = true;
      await _requestNotifications();
    }
    final now = DateTime.now();
    final today = todayIn(city, now);
    final entries = <Map<String, Object>>[];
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
        entries.add(
          prayerEntry(
            id: d * 10 + p.index,
            at: t,
            raw: settings.soundFile(p),
            silent: settings.sound(p) == PrayerSound.silent,
            title: titleFor(p, t),
            body: body,
            stopLabel: stopLabel,
          ),
        );
      }
    }
    await replaceAlarms(0, 69, entries);
    lastScheduled = entries.length;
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
