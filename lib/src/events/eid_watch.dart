import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/official_hijri.dart';
import '../app/settings.dart';
import '../contact/inbox.dart' show inboxCallbackDispatcher;
import '../firebase/firebase_config.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import 'eid_flyer.dart';

/// Vœux à envoyer : la fête, son jour, sa clé « déjà vu » et l'instant à
/// partir duquel on la souhaite (le Maghrib de la veille).
class EidNotice {
  const EidNotice(this.eid, this.day, this.key, this.from);

  final Eid eid;

  /// Jour de la fête (date grégorienne, à minuit).
  final DateTime day;
  final String key;
  final tz.TZDateTime from;
}

/// Fête en cours ou à venir dont l'admin a fixé la date pour le pays de
/// l'utilisateur, ou null. Une date seulement calculée ne compte pas : on ne
/// souhaite pas l'Aïd la veille avant l'annonce.
EidNotice? eidNotice(
  List<OfficialMonth> months,
  PrayerSettings prayers,
  int hijriAdjust,
  DateTime now,
) {
  final city = prayers.city;
  if (city == null) return null;
  final location = tz.getLocation(city.timezone);
  for (final m in months) {
    for (final e in Eid.values) {
      if (m.hMonth != e.month) continue;
      final s = m.start;
      final day = DateTime(s.year, s.month, s.day + e.day - 1 - hijriAdjust);
      final end = tz.TZDateTime(location, day.year, day.month, day.day, 18);
      if (!end.isAfter(now)) continue;
      final eve = DateTime(day.year, day.month, day.day - 1);
      final from = computeWithSettings(city, eve, prayers)[PrayerName.maghrib];
      return EidNotice(
        e,
        day,
        eidSeenKey(e, m.hYear),
        tz.TZDateTime.from(from, location),
      );
    }
  }
  return null;
}

/// Heure d'envoi : dès le Maghrib de la veille, ou tout de suite si la date
/// est connue plus tard, mais jamais entre minuit et 7 h.
tz.TZDateTime eidNoticeTime(EidNotice n, DateTime now) {
  final at = tz.TZDateTime.from(now, n.from.location);
  if (n.from.isAfter(at)) return n.from;
  if (at.hour >= 7) return at;
  return tz.TZDateTime(at.location, at.year, at.month, at.day, 7);
}

/// Période où le téléphone cherche la date de la prochaine fête : trois
/// jours avant la date calculée, jusqu'au lendemain de celle-ci.
({DateTime start, DateTime end}) eidWatchPeriod(DateTime now, int adjust) {
  final periods = [
    for (final e in Eid.values)
      if (nextEidDay(e, now, adjust) case final d)
        (
          start: DateTime(d.year, d.month, d.day - 3, eidWatchHour),
          end: DateTime(d.year, d.month, d.day + 2),
        ),
  ]..sort((a, b) => a.start.compareTo(b.start));
  return periods.first;
}

/// Les annonces tombent le soir : pas de lecture en ligne avant.
const eidWatchHour = 17;

/// Notification des vœux de l'Aïd, sans serveur (Android). Le soir où
/// l'admin fixe la date du pays, le téléphone la lit en arrière-plan
/// (toutes les 15 minutes environ, quand Android le permet) et la
/// notification part.
abstract final class EidWatch {
  static const task = 'imtidad-eid';
  static const notificationId = 1992;
  static const _langKey = 'eid.lang';
  static const _armedKey = 'eid.armed';

  /// Dernier envoi programmé : « clé|millisecondes ».
  static const _sentKey = 'eid.notified';

  static String payload(Eid e) => 'imtidad://eid?e=${e.name}';

  /// Depuis l'app ouverte : programme la notification si la date est connue,
  /// et prépare la vérification en arrière-plan.
  static Future<void> apply(String lang) async {
    if (!PrayerNotifications.supported) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, lang);
    await PrayerNotifications.init();
    await _notify(prefs, appSettings, prayerSettings);
    if (appSettings.remindEvents) {
      await _arm(prefs, appSettings.hijriAdjust);
    } else if (prefs.getString(_armedKey) != null) {
      // Événements éteints dans Notifications : plus rien à chercher.
      await Workmanager().cancelByUniqueName(task);
      await prefs.remove(_armedKey);
    }
  }

  static Future<void> _arm(SharedPreferences prefs, int adjust) async {
    // iPhone : pas de vérification régulière en arrière-plan ; les vœux
    // partent si l'app a été ouverte après l'annonce de la date.
    if (PrayerNotifications.isIphone) return;
    final now = DateTime.now();
    final p = eidWatchPeriod(now, adjust);
    final armed = p.start.toIso8601String();
    if (prefs.getString(_armedKey) == armed) return;
    await Workmanager().initialize(inboxCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      task,
      task,
      frequency: const Duration(minutes: 15),
      initialDelay: p.start.isAfter(now)
          ? p.start.difference(now)
          : Duration.zero,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.connected),
    );
    await prefs.setString(_armedKey, armed);
  }

  static Future<void> _notify(
    SharedPreferences prefs,
    AppSettings app,
    PrayerSettings prayers,
  ) async {
    final now = DateTime.now();
    final plugin = PrayerNotifications.plugin;
    final sent = (prefs.getString(_sentKey) ?? '').split('|');
    final sentAt = sent.length == 2 ? int.tryParse(sent[1]) ?? 0 : 0;
    final pending = sentAt > now.millisecondsSinceEpoch;
    final country = hijriCountry(prayers.city?.country);
    final n = eidNotice(
      country == null ? const [] : officialHijri.monthsFor(country),
      prayers,
      app.hijriAdjust,
      now,
    );
    if (!app.remindEvents || n == null || app.seenEvents.contains(n.key)) {
      // Événements éteints, date retirée, ou vœux déjà vus dans l'app.
      if (pending) {
        await plugin.cancel(id: notificationId);
        await prefs.remove(_sentKey);
      }
      return;
    }
    if (sent.first == n.key && !pending) return;
    final at = eidNoticeTime(n, now);
    if (sent.first == n.key && sentAt == at.millisecondsSinceEpoch) return;
    final l10n = lookupAppLocalizations(
      Locale(prefs.getString(_langKey) ?? 'fr'),
    );
    final title = n.eid == Eid.fitr ? l10n.eidFitrTitle : l10n.eidAdhaTitle;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'eid',
        l10n.eidChannel,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(l10n.eidWish),
      ),
      iOS: const DarwinNotificationDetails(),
    );
    if (at.isAfter(now)) {
      final exact =
          await PrayerNotifications.android?.canScheduleExactNotifications() ??
          false;
      await plugin.zonedSchedule(
        id: notificationId,
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: l10n.eidWish,
        payload: payload(n.eid),
      );
    } else {
      await plugin.show(
        id: notificationId,
        title: title,
        body: l10n.eidWish,
        notificationDetails: details,
        payload: payload(n.eid),
      );
    }
    await prefs.setString(_sentKey, '${n.key}|${at.millisecondsSinceEpoch}');
  }

  /// Exécuté en arrière-plan, app fermée.
  static Future<void> check() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    tzdata.initializeTimeZones();
    final app = await AppSettings.open();
    if (!app.remindEvents) return;
    final prayers = await PrayerSettings.open();
    officialHijri
      ..countryOf = (() => hijriCountry(prayers.city?.country))
      ..loadCache(prefs);
    final now = DateTime.now();
    final armed = DateTime.tryParse(prefs.getString(_armedKey) ?? '');
    if (armed != null && now.difference(armed).inDays > 6) {
      // Fête passée : l'app prépare la suivante à sa prochaine ouverture.
      await Workmanager().cancelByUniqueName(task);
      return;
    }
    final country = hijriCountry(prayers.city?.country);
    if (country == null) return;
    bool known() =>
        eidNotice(
          officialHijri.monthsFor(country),
          prayers,
          app.hijriAdjust,
          now,
        ) !=
        null;
    if (!known() && now.hour >= eidWatchHour) {
      final options = currentFirebaseOptions;
      if (options == null) return;
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      // Pas de connexion anonyme ici : on garde le compte du téléphone.
      final user = await FirebaseAuth.instance.authStateChanges().first;
      if (user == null) return;
      await officialHijri.refresh(prefs, OfficialHijri.fetchFirestore);
    }
    if (!known()) return;
    await PrayerNotifications.init();
    await _notify(prefs, app, prayers);
  }
}
