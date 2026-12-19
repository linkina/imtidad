import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

  /// Adhans joués par l'app (Kotlin : AdhanAlarms / AdhanService), qu'on
  /// peut couper avec les boutons volume ou marche/arrêt.
  static const _adhan = MethodChannel('imtidad/adhan');

  /// Numéros des adhans de prière (0 à 69) et de l'essai (98).
  static const _testId = 98;

  /// Programme [entries] à la place des adhans numérotés de [from] à [to].
  /// Faux si l'app ne sait pas le faire (ancienne version native) : on
  /// passe alors par une notification sonore classique.
  static Future<bool> _replaceAdhans(
    int from,
    int to,
    List<Map<String, Object>> entries,
  ) async {
    try {
      await _adhan.invokeMethod<void>('replace', {
        'from': from,
        'to': to,
        'entries': entries,
      });
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Map<String, Object> _adhanEntry({
    required int id,
    required DateTime at,
    required String raw,
    required String title,
    required String body,
    required String stopLabel,
  }) => {
    'id': id,
    'at': at.millisecondsSinceEpoch,
    'raw': raw,
    'title': title,
    'body': body,
    'stopLabel': stopLabel,
    'channelName': 'Prières · ${voiceNameOr(raw)}',
  };

  static Future<int> _adhanCount() async {
    try {
      return await _adhan.invokeMethod<int>('count') ?? 0;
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
      pending:
          (await _plugin.pendingNotificationRequests()).length +
          await _adhanCount(),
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
    final at = tz.TZDateTime.now(tz.UTC).add(const Duration(minutes: 1));
    final raw = settings?.soundFile(PrayerName.dhuhr);
    final silent = settings?.sound(PrayerName.dhuhr) == PrayerSound.silent;
    if (!silent &&
        isAdhanFile(raw) &&
        stopLabel != null &&
        await _replaceAdhans(_testId, _testId, [
          _adhanEntry(
            id: _testId,
            at: at,
            raw: raw!,
            title: title,
            body: body,
            stopLabel: stopLabel,
          ),
        ])) {
      return;
    }
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: 1998,
      scheduledDate: at,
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
    if (city == null) {
      await _replaceAdhans(0, 69, const []);
      return;
    }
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
    // Adhans joués par l'app, envoyés en une fois à la fin.
    final adhans = <Map<String, Object>>[];
    final nativeOk = await _replaceAdhans(0, 69, const []);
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
        final raw = settings.soundFile(p);
        if (nativeOk &&
            stopLabel != null &&
            settings.sound(p) != PrayerSound.silent &&
            isAdhanFile(raw)) {
          adhans.add(
            _adhanEntry(
              id: d * 10 + p.index,
              at: t,
              raw: raw!,
              title: titleFor(p, t),
              body: body,
              stopLabel: stopLabel,
            ),
          );
          lastScheduled++;
          continue;
        }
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
    if (adhans.isNotEmpty) await _replaceAdhans(0, 69, adhans);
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
