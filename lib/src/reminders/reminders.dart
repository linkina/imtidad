import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../groups/group_models.dart';
import '../groups/groups_store.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_store.dart';
import '../app/settings.dart';
import '../challenges/challenge_control.dart';
import '../challenges/challenges.dart';
import '../events/event_announce.dart';
import '../hifz/hifz_store.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../siyam/siyam_notifications.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_notifications.dart';
import '../wird/wird_store.dart';
import 'sounds.dart';

/// Sortes de rappels, de la plus importante à la moins importante : en mode
/// calme, ce sont les premières qui restent.
/// [event] : annonce d'un défi (entrée dans les mois sacrés), une fois par
/// période.
enum ReminderKind {
  fasting,
  adhkar,
  hifz,
  wird,
  groups,
  streak,
  kahf,
  mulk,
  event,
}

/// Un rappel à programmer.
class PlannedReminder {
  const PlannedReminder(
    this.kind,
    this.time,
    this.title,
    this.body, {
    this.moment,
    this.challenge,
    this.custom,
  });

  final ReminderKind kind;
  final tz.TZDateTime time;
  final String title;
  final String body;

  /// Séance des adhkar (rappels d'adhkar seulement).
  final AdhkarMoment? moment;

  /// Défi annoncé (annonces seulement).
  final ChallengeId? challenge;

  /// Défi de la console annoncé (identifiant), à la place de [challenge].
  final String? custom;

  /// Contenu ouvert quand on touche la notification.
  String get payload => reminderPayload(
    kind,
    moment: moment,
    challenge: challenge,
    custom: custom,
  );

  @override
  bool operator ==(Object other) =>
      other is PlannedReminder &&
      other.kind == kind &&
      other.time == time &&
      other.title == title &&
      other.body == body &&
      other.moment == moment &&
      other.challenge == challenge &&
      other.custom == custom;

  @override
  int get hashCode =>
      Object.hash(kind, time, title, body, moment, challenge, custom);
}

/// Adresse du contenu de chaque rappel (lue par l'écran principal, comme
/// les liens des widgets).
String reminderPayload(
  ReminderKind kind, {
  AdhkarMoment? moment,
  ChallengeId? challenge,
  String? custom,
}) => switch (kind) {
  ReminderKind.fasting => 'imtidad://siyam',
  ReminderKind.adhkar =>
    moment == null ? 'imtidad://adhkar' : 'imtidad://adhkar?m=${moment.name}',
  ReminderKind.hifz => 'imtidad://hifz',
  ReminderKind.wird || ReminderKind.streak => 'imtidad://wird',
  ReminderKind.groups => 'imtidad://groups',
  ReminderKind.kahf => 'imtidad://sura?n=18',
  ReminderKind.mulk => 'imtidad://sura?n=67',
  ReminderKind.event =>
    custom != null
        ? 'imtidad://challenge?custom=$custom'
        : challenge == null
        ? 'imtidad://home'
        : 'imtidad://challenge?id=${challenge.name}',
};

/// Textes des rappels, dans la langue de l'app.
class ReminderTexts {
  const ReminderTexts({
    required this.fastTitle,
    required this.fastBody,
    required this.hifzTitle,
    required this.hifzBody,
    required this.wirdTitle,
    required this.wirdBody,
    required this.streakTitle,
    required this.streakBody,
    required this.kahfTitle,
    required this.kahfBody,
    required this.mulkTitle,
    required this.mulkBody,
    required this.adhkarMorningTitle,
    required this.adhkarEveningTitle,
    required this.adhkarBody,
    this.groupTitle = '',
    this.groupBody = _noBody,
    this.eventTitle,
    this.eventBody,
    this.lang = 'ar',
    this.recapTitle = '',
    this.recapBody = '',
  });

  static String _noBody(String parts) => parts;

  final String Function(FastReminder r) fastTitle;
  final String Function(FastReminder r) fastBody;
  final String hifzTitle, hifzBody;
  final String wirdTitle, wirdBody;
  final String streakTitle, streakBody;
  final String kahfTitle, kahfBody;
  final String mulkTitle, mulkBody;
  final String adhkarMorningTitle, adhkarEveningTitle, adhkarBody;
  final String groupTitle;

  /// Récap de la semaine des cercles (le dimanche).
  final String recapTitle, recapBody;

  /// Texte du rappel de groupe, avec la liste des parts à lire.
  final String Function(String parts) groupBody;

  /// Titre et texte de l'annonce d'un défi (sans eux, pas d'annonce).
  final String Function(AppEvent e)? eventTitle, eventBody;

  /// Langue de l'app, pour les textes des défis de la console.
  final String lang;
}

/// Événements annoncés aussi par une notification, en plus de la fenêtre
/// à l'ouverture de l'app.
const notifiedEvents = [AppEvent.sacredMonths];

/// Heure de la notification d'annonce.
const eventReminderHour = 10;

/// Notifications d'annonce : une seule par événement, le premier jour où
/// son défi est ouvert, à [eventReminderHour], tant que la fenêtre n'a pas
/// été vue cette année. Faite par l'app sur le téléphone, sans serveur.
List<(tz.TZDateTime, AppEvent)> eventReminderTimes(
  AppSettings app,
  tz.Location location,
  DateTime now, {
  int days = reminderDays,
}) {
  final n = tz.TZDateTime.from(now, location);
  final seen = app.seenEvents;
  return [
    for (final e in notifiedEvents)
      if (Iterable.generate(days + 1, (d) {
                return tz.TZDateTime(
                  location,
                  n.year,
                  n.month,
                  n.day + d,
                  eventReminderHour,
                );
              })
              .where(
                (t) =>
                    t.isAfter(n) &&
                    challengeOpen(e.challenge, t, app.hijriAdjust) &&
                    !seen.contains(eventSeenKey(e, t, app.hijriAdjust)),
              )
              .firstOrNull
          case final t?)
        (t, e),
  ];
}

/// Notifications des défis de la console qui ont une fenêtre (« popup ») :
/// une seule par défi, le premier jour ouvert, à [eventReminderHour], tant
/// que la fenêtre n'a pas été vue.
List<(tz.TZDateTime, CustomChallenge)> customReminderTimes(
  AppSettings app,
  tz.Location location,
  DateTime now, {
  ChallengeControl? control,
  int days = reminderDays,
}) {
  final n = tz.TZDateTime.from(now, location);
  final seen = app.seenEvents;
  final c = control ?? challengeControl;
  return [
    for (final x in c.data.custom)
      if (x.popup && !seen.contains(customSeenKey(x)))
        if (Iterable.generate(
              days + 1,
              (d) => tz.TZDateTime(
                location,
                n.year,
                n.month,
                n.day + d,
                eventReminderHour,
              ),
            ).where((t) => t.isAfter(n) && x.isOpen(t)).firstOrNull
            case final t?)
          (t, x),
  ];
}

/// Heure du récap de la semaine des cercles (dimanche, 19 h).
const circleRecapMinutes = 19 * 60;

/// Minutes après le Fajr et l'Asr pour le rappel des adhkar.

const adhkarMinutesAfterPrayer = 20;

/// Rappels des adhkar : après le Fajr (matin) et après l'Asr (soir), ou à
/// 7 h et 17 h sans ville. Pas de rappel pour une séance déjà faite.
List<(tz.TZDateTime, AdhkarMoment)> adhkarReminderTimes(
  AdhkarStore store,
  PrayerSettings prayers,
  tz.Location location,
  DateTime now, {
  int days = reminderDays,
}) {
  if (!store.remindMorning && !store.remindEvening) return const [];
  final city = prayers.city;
  final n = tz.TZDateTime.from(now, location);
  final out = <(tz.TZDateTime, AdhkarMoment)>[];
  for (var d = 0; d <= days; d++) {
    final day = DateTime(n.year, n.month, n.day + d);
    final times = city == null ? null : computeWithSettings(city, day, prayers);
    for (final m in AdhkarMoment.values) {
      if (!(m == AdhkarMoment.morning
          ? store.remindMorning
          : store.remindEvening)) {
        continue;
      }
      if (store.done(day, m)) continue;
      final t = times == null
          ? tz.TZDateTime(
              location,
              day.year,
              day.month,
              day.day,
              m == AdhkarMoment.morning ? 7 : 17,
            )
          : times[m == AdhkarMoment.morning ? PrayerName.fajr : PrayerName.asr]
                .add(const Duration(minutes: adhkarMinutesAfterPrayer));
      if (t.isAfter(n)) out.add((t, m));
    }
  }
  return out;
}

/// Minutes après l'Isha pour le rappel d'Al-Mulk.
const mulkMinutesAfterIsha = 30;

/// Heure du rappel d'Al-Mulk quand aucune ville n'est choisie (21 h).
const mulkDefaultMinutes = 21 * 60;

/// Rappel d'Al-Mulk du soir de [day] : à l'heure fixe choisie, sinon
/// [mulkMinutesAfterIsha] après l'Isha de la ville, ou à
/// [mulkDefaultMinutes] sans ville.
tz.TZDateTime mulkReminderTime(
  AppSettings app,
  PrayerSettings prayers,
  tz.Location location,
  DateTime day,
) {
  final city = prayers.city;
  final fixed = app.mulkMinutes;
  if (fixed == null && city != null) {
    return computeWithSettings(
      city,
      day,
      prayers,
    )[PrayerName.isha].add(const Duration(minutes: mulkMinutesAfterIsha));
  }
  final m = fixed ?? mulkDefaultMinutes;
  return tz.TZDateTime(location, day.year, day.month, day.day, m ~/ 60, m % 60);
}

/// Rappels d'Al-Mulk des prochains jours. On part de la veille : l'été, au
/// nord, Isha + 30 minutes peut tomber après minuit.
List<tz.TZDateTime> mulkReminderTimes(
  AppSettings app,
  PrayerSettings prayers,
  tz.Location location,
  DateTime now, {
  int days = reminderDays,
}) {
  final n = tz.TZDateTime.from(now, location);
  return [
    for (var d = -1; d <= days; d++)
      mulkReminderTime(
        app,
        prayers,
        location,
        DateTime(n.year, n.month, n.day + d),
      ),
  ].where((t) => t.isAfter(n)).toList();
}

/// Heure du rappel avant l'échéance d'une part ([PendingItem.remindBefore]),
/// ou null si elle est passée.
tz.TZDateTime? groupDeadlineReminder(
  PendingItem item,
  DateTime now,
  tz.Location location,
) {
  final deadline = item.deadline;
  if (deadline == null) return null;
  final t = tz.TZDateTime.fromMillisecondsSinceEpoch(
    location,
    deadline,
  ).subtract(Duration(minutes: item.remindBefore));
  return t.isAfter(tz.TZDateTime.from(now, location)) ? t : null;
}

/// Nombre de jours programmés d'avance : les rappels continuent même si
/// l'app n'est pas ouverte pendant deux semaines.
const reminderDays = 14;

/// Heures quotidiennes à [minutes] sur [days] jours, à partir de
/// maintenant ; [onDay] filtre les jours.
List<tz.TZDateTime> dailyTimes(
  tz.Location location,
  int minutes,
  DateTime now, {
  int days = reminderDays,
  bool Function(tz.TZDateTime day)? onDay,
}) {
  final n = tz.TZDateTime.from(now, location);
  return [
    for (var d = 0; d <= days; d++)
      tz.TZDateTime(
        location,
        n.year,
        n.month,
        n.day + d,
        minutes ~/ 60,
        minutes % 60,
      ),
  ].where((t) => t.isAfter(n) && (onDay?.call(t) ?? true)).toList();
}

/// Tous les rappels (hors prières) des prochains jours. En mode calme, on
/// garde au plus [AppSettings.calmMax] rappels par jour, les plus
/// importants d'abord.
List<PlannedReminder> planReminders({
  required AppSettings app,
  required PrayerSettings prayers,
  required WirdStore wird,
  required HifzStore hifz,
  required SiyamStore siyam,
  required AdhkarStore adhkar,
  required ReminderTexts texts,
  required DateTime now,
  GroupsStore? groups,
  String Function(PendingPart p)? partLabel,
}) {
  final groupPending = groups == null || !groups.remind
      ? const <PendingPart>[]
      : groups.pending;
  final city = prayers.city;
  final location = city == null ? tz.local : tz.getLocation(city.timezone);
  // Une section sans onglet n'envoie aucun rappel.
  final out = <PlannedReminder>[
    if (app.shows(AppSection.siyam))
      for (final r in planFastReminders(
        siyam,
        prayers,
        app.hijriAdjust,
        now,
        days: reminderDays,
      ))
        PlannedReminder(
          ReminderKind.fasting,
          r.time,
          texts.fastTitle(r),
          texts.fastBody(r),
        ),
    if (app.shows(AppSection.adhkar))
      for (final (t, m) in adhkarReminderTimes(adhkar, prayers, location, now))
        PlannedReminder(
          ReminderKind.adhkar,
          t,
          m == AdhkarMoment.morning
              ? texts.adhkarMorningTitle
              : texts.adhkarEveningTitle,
          texts.adhkarBody,
          moment: m,
        ),
    if (hifz.reminder && app.shows(AppSection.hifz))
      for (final t in dailyTimes(location, hifz.reminderMinutes, now))
        PlannedReminder(ReminderKind.hifz, t, texts.hifzTitle, texts.hifzBody),
    if (wird.remind && app.shows(AppSection.wird))
      for (final t in dailyTimes(location, wird.remindMinutes, now))
        PlannedReminder(ReminderKind.wird, t, texts.wirdTitle, texts.wirdBody),
    // Parts sans échéance : chaque jour à l'heure choisie.
    if (groupPending.any((p) => p.item.deadline == null))
      for (final t in dailyTimes(location, groups!.remindMinutes, now))
        PlannedReminder(
          ReminderKind.groups,
          t,
          texts.groupTitle,
          texts.groupBody(
            groupPending
                .where((p) => p.item.deadline == null)
                .map((p) => partLabel?.call(p) ?? '${p.item.from}')
                .join(', '),
          ),
        ),
    // Parts avec échéance : 3 h avant pour une khatma du jour, la veille
    // sinon (une seule fois, pas de rappel quotidien).
    for (final p in groupPending)
      if (groupDeadlineReminder(p.item, now, location) case final t?)
        PlannedReminder(
          ReminderKind.groups,
          t,
          texts.groupTitle,
          texts.groupBody(partLabel?.call(p) ?? '${p.item.from}'),
        ),
    // Récap de la semaine des cercles : le dimanche à 19 h.
    if (groups != null && groups.remind && groups.circleCount > 0)
      for (final t in dailyTimes(
        location,
        circleRecapMinutes,
        now,
        onDay: (d) => d.weekday == DateTime.sunday,
      ))
        PlannedReminder(
          ReminderKind.groups,
          t,
          texts.recapTitle,
          texts.recapBody,
        ),
    if (app.shows(AppSection.wird))
      for (final t in streakReminderTimes(
        wird,
        location,
        now,
        days: reminderDays,
      ))
        PlannedReminder(
          ReminderKind.streak,
          t,
          texts.streakTitle,
          texts.streakBody,
        ),
    if (app.remindKahf)
      for (final t in dailyTimes(
        location,
        app.kahfMinutes,
        now,
        onDay: (d) => d.weekday == DateTime.friday,
      ))
        PlannedReminder(ReminderKind.kahf, t, texts.kahfTitle, texts.kahfBody),
    if (app.remindMulk)
      for (final t in mulkReminderTimes(app, prayers, location, now))
        PlannedReminder(ReminderKind.mulk, t, texts.mulkTitle, texts.mulkBody),
    if (texts.eventTitle != null && texts.eventBody != null)
      for (final (t, e) in eventReminderTimes(app, location, now))
        PlannedReminder(
          ReminderKind.event,
          t,
          texts.eventTitle!(e),
          texts.eventBody!(e),
          challenge: e.challenge,
        ),
    for (final (t, c) in customReminderTimes(app, location, now))
      PlannedReminder(
        ReminderKind.event,
        t,
        CustomChallenge.pick(c.title, texts.lang),
        switch (CustomChallenge.pick(c.body, texts.lang)) {
          '' => CustomChallenge.pick(c.title, texts.lang),
          final b => b,
        },
        custom: c.id,
      ),
  ];
  if (app.calm) {
    final byDay = <String, List<PlannedReminder>>{};
    for (final r in out) {
      byDay
          .putIfAbsent('${r.time.year}-${r.time.month}-${r.time.day}', () => [])
          .add(r);
    }
    out
      ..clear()
      ..addAll([
        for (final day in byDay.values)
          ...(day..sort((a, b) => a.kind.index.compareTo(b.kind.index))).take(
            app.calmMax,
          ),
      ]);
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

/// Programme les rappels sur le téléphone (numéros 1000 à 1199).
abstract final class Reminders {
  static const _first = 1000;
  static const _max = 200;

  static List<PlannedReminder>? _last;

  static String _channel(ReminderKind k) => switch (k) {
    ReminderKind.fasting => 'fasting',
    ReminderKind.hifz => 'hifz',
    ReminderKind.adhkar || ReminderKind.event => 'adhkar',
    ReminderKind.groups => 'groups',
    _ => 'wird',
  };

  static String _channelName(ReminderKind k) => switch (k) {
    ReminderKind.fasting => 'Jeûne',
    ReminderKind.hifz => 'Hifz',
    ReminderKind.adhkar || ReminderKind.event => 'Adhkar',
    ReminderKind.groups => 'Groupes',
    _ => 'Wird',
  };

  /// Ne touche aux notifications que si la liste a changé.
  static Future<void> apply(
    List<PlannedReminder> plan, {
    bool force = false,
  }) async {
    if (!PrayerNotifications.supported) return;
    final last = _last;
    if (!force &&
        last != null &&
        last.length == plan.length &&
        Iterable.generate(plan.length).every((i) => last[i] == plan[i])) {
      return;
    }
    await PrayerNotifications.init();
    final plugin = PrayerNotifications.plugin;
    for (var i = 0; i < _max; i++) {
      await plugin.cancel(id: _first + i);
    }
    final exact =
        await PrayerNotifications.android?.canScheduleExactNotifications() ??
        false;
    for (var i = 0; i < plan.length && i < _max; i++) {
      final r = plan[i];
      await plugin.zonedSchedule(
        id: _first + i,
        scheduledDate: r.time,
        notificationDetails: NotificationDetails(
          android: () {
            final sound = prayerSettings.reminderSound(_channel(r.kind));
            return soundDetails(
              channel: _channel(r.kind),
              channelName: _channelName(r.kind),
              raw: sound.raw,
              silent: sound == ReminderSound.silent,
            );
          }(),
        ),
        androidScheduleMode: exact && r.kind == ReminderKind.fasting
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
        payload: r.payload,
      );
    }
    // Seulement après réussite : sinon on réessaie au prochain changement.
    _last = plan;
  }
}
