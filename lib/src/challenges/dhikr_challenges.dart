import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../prayer/prayer_settings.dart';

/// Prières après lesquelles on lit Ayat al-Kursi.
const kursiPrayers = [
  PrayerName.fajr,
  PrayerName.dhuhr,
  PrayerName.asr,
  PrayerName.maghrib,
  PrayerName.isha,
];

/// Objectif des salawat du vendredi.
const salawatGoal = 100;

/// Défis d'adhkar avec suivi propre : Ayat al-Kursi après chaque prière
/// (par jour) et salawat × 100 (par vendredi).
class DhikrChallengeStore extends ChangeNotifier {
  DhikrChallengeStore._(this._db, this._state, this._clock);

  final Database _db;
  final Map<String, Object?> _state;
  final DateTime Function() _clock;

  static const storeName = 'challenges_state';
  static final _store = stringMapStoreFactory.store(storeName);
  static const _key = 'state';

  static Future<DhikrChallengeStore> open(
    Database db, {
    DateTime Function()? clock,
  }) async {
    final state = Map<String, Object?>.of(
      await _store.record(_key).get(db) ?? const {},
    );
    return DhikrChallengeStore._(db, state, clock ?? DateTime.now);
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  DateTime get today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  Map<String, Object?> _map(String name) =>
      ((_state[name] as Map?) ?? const {}).cast<String, Object?>();

  // ---- Ayat al-Kursi ----

  /// Prières après lesquelles Ayat al-Kursi a été lue le jour [day].
  Set<PrayerName> kursiOn(DateTime day) => {
    for (final n in ((_map('kursi')[dayKey(day)] as List?) ?? const []))
      ...PrayerName.values.where((p) => p.name == n),
  };

  Future<void> setKursi(DateTime day, PrayerName p, bool done) async {
    final m = Map<String, Object?>.of(_map('kursi'));
    final set = kursiOn(day);
    done ? set.add(p) : set.remove(p);
    m[dayKey(day)] = [
      for (final x in kursiPrayers)
        if (set.contains(x)) x.name,
    ];
    _state['kursi'] = m;
    await _save();
  }

  /// Jours où Ayat al-Kursi a été lue après les 5 prières.
  Iterable<DateTime> get kursiFullDays => [
    for (final e in _map('kursi').entries)
      if (((e.value as List?) ?? const []).length >= kursiPrayers.length)
        DateTime.parse(e.key),
  ];

  // ---- Salawat ----

  /// Vendredi du défi en cours : le jeudi soir compte pour le lendemain.
  static DateTime fridayOf(DateTime day) => day.weekday == DateTime.thursday
      ? DateTime(day.year, day.month, day.day + 1)
      : DateTime(day.year, day.month, day.day);

  int salawatOn(DateTime friday) =>
      ((_map('salawat')[dayKey(friday)] as num?) ?? 0).toInt();

  Future<void> setSalawat(DateTime friday, int count) async {
    final m = Map<String, Object?>.of(_map('salawat'));
    m[dayKey(friday)] = count < 0 ? 0 : count;
    _state['salawat'] = m;
    await _save();
  }

  /// Vendredis où l'objectif des salawat a été atteint.
  Iterable<DateTime> get salawatFridays => [
    for (final e in _map('salawat').entries)
      if (((e.value as num?) ?? 0) >= salawatGoal) DateTime.parse(e.key),
  ];

  // ---- Tasbih des mois sacrés ----

  Map<String, Object?> _tasbihOf(String period) =>
      ((_map('tasbih')[period] as Map?) ?? const {}).cast<String, Object?>();

  /// Compte de la formule [formula] pendant la période [period] (voir
  /// monthTasbihPeriod).
  int monthTasbih(String period, String formula) =>
      ((_tasbihOf(period)[formula] as num?) ?? 0).toInt();

  /// Total de toutes les formules pendant [period].
  int monthTasbihTotal(String period) =>
      _tasbihOf(period).values
          .fold(0, (a, v) => a + ((v as num?) ?? 0).toInt());

  Future<void> setMonthTasbih(String period, String formula, int count) async {
    final all = Map<String, Object?>.of(_map('tasbih'));
    final m = Map<String, Object?>.of(_tasbihOf(period));
    m[formula] = count < 0 ? 0 : count;
    all[period] = m;
    _state['tasbih'] = all;
    await _save();
  }

  Future<void> _save() async {
    await _store.record(_key).put(_db, _state);
    notifyListeners();
  }
}

late DhikrChallengeStore dhikrChallengeStore;
