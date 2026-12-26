import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications programmées sur iPhone, à partir des mêmes entrées que le
/// côté Kotlin d'Android (AdhanAlarms).
///
/// iOS garde au plus 64 notifications en attente par app, prières et rappels
/// ensemble : on programme les plus proches, et la suite à chaque ouverture
/// de l'app.
class IphoneAlarms {
  IphoneAlarms(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// Quatre places libres pour les autres notifications (Aïd, essai…).
  static const maxPending = 60;

  /// Entrées de chaque plage de numéros (prières, rappels, essai).
  final _ranges = <(int, int), List<Map<String, Object>>>{};
  Future<void> _last = Future.value();

  /// Programme [entries] à la place des notifications numérotées de [from]
  /// à [to]. Un appel à la fois : les plages partagent les 64 places.
  Future<void> replace(int from, int to, List<Map<String, Object>> entries) {
    _ranges[(from, to)] = entries;
    final run = _last.then((_) => _apply());
    _last = run.catchError((Object _) {});
    return run;
  }

  Future<void> _apply() async {
    final ranges = {..._ranges};
    for (final r in await _plugin.pendingNotificationRequests()) {
      if (ranges.keys.any((k) => r.id >= k.$1 && r.id <= k.$2)) {
        await _plugin.cancel(id: r.id);
      }
    }
    for (final e in nearestEntries(
      ranges.values.expand((l) => l),
      DateTime.now(),
    )) {
      await _plugin.zonedSchedule(
        id: e['id']! as int,
        scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(
          tz.UTC,
          e['at']! as int,
        ),
        notificationDetails: NotificationDetails(
          iOS: iphoneSound(
            e['raw'] as String?,
            silent: e['silent'] as bool? ?? false,
          ),
        ),
        // Sans effet sur iPhone, mais demandé par le plugin.
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        title: e['title'] as String?,
        body: e['body'] as String?,
        payload: e['payload'] as String?,
      );
    }
  }
}

/// Les [IphoneAlarms.maxPending] prochaines entrées, dans l'ordre.
List<Map<String, Object>> nearestEntries(
  Iterable<Map<String, Object>> entries,
  DateTime now,
) {
  final ms = now.millisecondsSinceEpoch;
  final next = [
    for (final e in entries)
      if ((e['at']! as int) > ms) e,
  ]..sort((a, b) => (a['at']! as int).compareTo(b['at']! as int));
  return next.take(IphoneAlarms.maxPending).toList();
}

/// Son d'une notification sur iPhone : fichier `<raw>.caf` de l'app
/// (ios/Runner/Sounds, 30 secondes au plus), sinon le son du téléphone.
DarwinNotificationDetails iphoneSound(String? raw, {bool silent = false}) =>
    DarwinNotificationDetails(
      presentSound: !silent,
      sound: silent || raw == null || raw.isEmpty ? null : '$raw.caf',
    );
