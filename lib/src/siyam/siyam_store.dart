import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:sembast/sembast.dart';

import '../app/official_hijri.dart';
import '../ramadan/ramadan_test_mode.dart';

/// Type d'un jour jeûné.
enum FastKind { ramadan, qada, bid, mondayThursday, voluntary }

/// Moment des rappels de jeûne.
enum ReminderTime { eve, suhoor, both }

/// Date hégirienne d'un jour : date officielle du pays si elle est connue,
/// sinon calendrier calculé. Le décalage manuel des réglages s'ajoute dans
/// les deux cas.
HijriCalendar hijriOf(DateTime day, int adjustDays) => realHijriOf(
  hijriTestShiftDays == 0
      ? day
      : DateTime(day.year, day.month, day.day + hijriTestShiftDays, 12),
  adjustDays,
);

/// Comme [hijriOf], sans le jour de Ramadan simulé pour le test.
HijriCalendar realHijriOf(DateTime day, int adjustDays) {
  final d = DateTime(day.year, day.month, day.day + adjustDays, 12);
  final official = officialHijri.lookup(d);
  return official == null
      ? HijriCalendar.fromDate(d)
      : (official..wkDay = day.weekday);
}

bool isMondayOrThursday(DateTime d) =>
    d.weekday == DateTime.monday || d.weekday == DateTime.thursday;

/// Ayyam al-bid : 13, 14 et 15 du mois hégirien (hors Ramadan).
bool isWhiteDay(HijriCalendar h) =>
    h.hMonth != 9 && h.hDay >= 13 && h.hDay <= 15;

/// Type proposé pour un jeûne ce jour-là, d'après le calendrier.
FastKind suggestedKind(DateTime d, int adjustDays) {
  final h = hijriOf(d, adjustDays);
  if (h.hMonth == 9) return FastKind.ramadan;
  if (isWhiteDay(h)) return FastKind.bid;
  if (isMondayOrThursday(d)) return FastKind.mondayThursday;
  return FastKind.voluntary;
}

/// Jours jeûnés, qada et rappels, dans la base locale.
class SiyamStore extends ChangeNotifier {
  SiyamStore._(this._db, this._state, this._days, this._clock);

  final Database _db;
  final Map<String, Object?> _state;
  final Map<String, FastKind> _days;
  final DateTime Function() _clock;

  static final _stateStore = stringMapStoreFactory.store('siyam_state');
  static final _dayStore = stringMapStoreFactory.store('siyam_days');
  static const _stateKey = 'state';

  static Future<SiyamStore> open(
    Database db, {
    DateTime Function()? clock,
  }) async {
    final state = Map<String, Object?>.of(
      await _stateStore.record(_stateKey).get(db) ?? const {},
    );
    final days = <String, FastKind>{
      for (final r in await _dayStore.find(db))
        r.key: FastKind.values.firstWhere(
          (k) => k.name == r.value['kind'],
          orElse: () => FastKind.voluntary,
        ),
    };
    return SiyamStore._(db, state, days, clock ?? DateTime.now);
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _parse(String key) => DateTime.parse(key);

  DateTime get today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  // ---- Jours jeûnés ----

  FastKind? kindOn(DateTime d) => _days[dayKey(d)];

  /// Tous les jours jeûnés (pour « Mon avancement »).
  Map<DateTime, FastKind> get history => {
    for (final e in _days.entries) _parse(e.key): e.value,
  };
  bool fasted(DateTime d) => _days.containsKey(dayKey(d));

  /// Note [d] comme jeûné. Un jour de qada fait baisser le compteur.
  Future<void> markFast(DateTime d, FastKind kind) async {
    final key = dayKey(d);
    final old = _days[key];
    if (old == kind) return;
    if (old == FastKind.qada) _state['qada'] = qadaRemaining + 1;
    if (kind == FastKind.qada) {
      _state['qada'] = qadaRemaining > 0 ? qadaRemaining - 1 : 0;
    }
    _days[key] = kind;
    await _dayStore.record(key).put(_db, {'kind': kind.name});
    await _saveState();
  }

  /// Retire le jeûne de [d]. Un jour de qada retiré revient au compteur.
  Future<void> unmarkFast(DateTime d) async {
    final key = dayKey(d);
    final old = _days.remove(key);
    if (old == null) return;
    if (old == FastKind.qada) _state['qada'] = qadaRemaining + 1;
    await _dayStore.record(key).delete(_db);
    await _saveState();
  }

  // ---- Qada ----

  int get qadaRemaining => (_state['qada'] as int?) ?? 0;

  Future<void> setQada(int n) async {
    _state['qada'] = n < 0 ? 0 : n;
    await _saveState();
  }

  // ---- Statistiques ----

  int fastsInMonth(int year, int month) => _days.keys.where((k) {
    final d = _parse(k);
    return d.year == year && d.month == month;
  }).length;

  int get totalFasts => _days.length;

  int get qadaDone => _days.values.where((k) => k == FastKind.qada).length;

  /// Jours jeûnés pendant le dernier Ramadan (celui en cours s'il a commencé).
  int ramadanFasts(int adjustDays) {
    final h = hijriOf(today, adjustDays);
    final year = h.hMonth >= 9 ? h.hYear : h.hYear - 1;
    return _days.keys.where((k) {
      final hd = hijriOf(_parse(k), adjustDays);
      return hd.hYear == year && hd.hMonth == 9;
    }).length;
  }

  /// Lundis et jeudis jeûnés à la suite, en remontant depuis aujourd'hui.
  /// Le jour même ne casse pas la série tant qu'il n'est pas terminé.
  int get mondayThursdayStreak {
    var n = 0;
    final start = today;
    var d = start;
    for (var i = 0; i < 3660; i++) {
      if (isMondayOrThursday(d)) {
        if (fasted(d)) {
          n++;
        } else if (d != start) {
          break;
        }
      }
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// Jours jeûnés dans le mois hégirien [hMonth] de l'année [hYear], du
  /// jour [fromDay] au jour [toDay].
  int fastsInHijri(
    int hYear,
    int hMonth,
    int adjustDays, {
    int fromDay = 1,
    int toDay = 30,
  }) => _days.keys.where((k) {
    final h = hijriOf(_parse(k), adjustDays);
    return h.hYear == hYear &&
        h.hMonth == hMonth &&
        h.hDay >= fromDay &&
        h.hDay <= toDay;
  }).length;

  /// Les dates hégiriennes officielles ont changé : les écrans et les
  /// rappels qui suivent ce store se recalculent.
  void calendarChanged() => notifyListeners();

  // ---- Rappels ----

  bool get remindMondayThursday => _state['remind_mt'] == true;
  bool get remindWhiteDays => _state['remind_bid'] == true;

  ReminderTime get reminderTime => ReminderTime.values.firstWhere(
    (t) => t.name == _state['remind_time'],
    orElse: () => ReminderTime.eve,
  );

  Future<void> setReminders({
    bool? mondayThursday,
    bool? whiteDays,
    ReminderTime? time,
  }) async {
    if (mondayThursday != null) _state['remind_mt'] = mondayThursday;
    if (whiteDays != null) _state['remind_bid'] = whiteDays;
    if (time != null) _state['remind_time'] = time.name;
    await _saveState();
  }

  Future<void> _saveState() async {
    await _stateStore.record(_stateKey).put(_db, _state);
    notifyListeners();
  }
}

late SiyamStore siyamStore;
