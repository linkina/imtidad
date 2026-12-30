import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../app/settings.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../siyam/siyam_store.dart' show hijriOf;
import '../wird/wird_store.dart' show khatmaDailyPages, remainingPages;

/// Mois de Ramadan en cours : année hégirienne, jour, premier et dernier
/// jour (grégoriens).
@immutable
class RamadanPeriod {
  const RamadanPeriod(this.hYear, this.day, this.start, this.end);

  final int hYear;

  /// Jour de Ramadan (1 à 30).
  final int day;
  final DateTime start;

  /// Dernier jour prévu : veille du 1er Shawwal d'après le calendrier
  /// (officiel du pays s'il est connu), recalculé chaque jour.
  final DateTime end;
}

/// Ramadan en cours à [now], ou null en dehors de Ramadan.
RamadanPeriod? ramadanPeriod(DateTime now, int hijriAdjust) {
  final h = hijriOf(now, hijriAdjust);
  if (h.hMonth != 9) return null;
  final start = DateTime(now.year, now.month, now.day - (h.hDay - 1));
  var end = DateTime(start.year, start.month, start.day + 29);
  // Le mois a 29 jours si le 30e jour est déjà le 1er Shawwal.
  final day30 = hijriOf(end, hijriAdjust);
  if (day30.hMonth != 9) {
    end = DateTime(start.year, start.month, start.day + 28);
  }
  return RamadanPeriod(h.hYear, h.hDay, start, end);
}

/// Le Ramadan de l'année [hYear] est-il encore à venir ? Quelques jours de
/// marge : si la date officielle recule au début du mois, un vrai Ramadan
/// déjà commencé n'est pas pris pour un Ramadan à venir.
bool ramadanToCome(int hYear, DateTime now, int hijriAdjust) {
  final h = hijriOf(DateTime(now.year, now.month, now.day + 5), hijriAdjust);
  return hYear > h.hYear || (hYear == h.hYear && h.hMonth < 9);
}

/// Wird de Ramadan : un second wird, sous le wird habituel, avec sa propre
/// position depuis le début du Coran et un nombre de khatmas visé pour le
/// mois. Ce qui est lu compte dans l'objectif du jour (même journal que le
/// wird), sans déplacer la position du wird habituel.
class RamadanWird extends ChangeNotifier {
  RamadanWird._(this._db, this._state);

  final Database _db;
  final Map<String, Object?> _state;

  static final _store = stringMapStoreFactory.store('ramadan_state');
  static const _key = 'state';

  static Future<RamadanWird> open(Database db) async => RamadanWird._(
    db,
    Map<String, Object?>.of(await _store.record(_key).get(db) ?? const {}),
  );

  /// Année hégirienne du Ramadan pour lequel l'utilisateur a répondu.
  int? get season => _state['season'] as int?;

  /// Khatmas visées (0 : pas de wird de Ramadan cette année).
  int get goal => (_state['goal'] as int?) ?? 0;

  Riwaya? get riwaya =>
      Riwaya.values.where((r) => r.name == _state['riwaya']).firstOrNull;

  /// Prochain verset à lire dans le wird de Ramadan.
  int get position => (_state['pos'] as int?) ?? 0;

  /// Khatmas terminées pendant ce Ramadan.
  int get completed => (_state['done'] as int?) ?? 0;

  /// Wird de Ramadan en cours pendant [period].
  bool active(RamadanPeriod? period) =>
      period != null && season == period.hYear && goal > 0 && riwaya != null;

  /// La question du début de Ramadan n'a pas encore reçu de réponse.
  bool needsQuestion(RamadanPeriod? period) =>
      period != null && season != period.hYear;

  /// Commence le wird de Ramadan au début du Coran.
  Future<void> start(RamadanPeriod period, int goal, Riwaya riwaya) async {
    _state
      ..clear()
      ..['season'] = period.hYear
      ..['goal'] = goal
      ..['riwaya'] = riwaya.name
      ..['pos'] = 0
      ..['done'] = 0;
    await _save();
  }

  /// Change le nombre de khatmas visé, sans perdre la lecture faite.
  Future<void> setGoal(int goal) async {
    _state['goal'] = goal;
    await _save();
  }

  /// Copie non enregistrée avec un autre nombre de khatmas (aperçu).
  RamadanWird withGoal(int goal) =>
      RamadanWird._(_db, Map.of(_state)..['goal'] = goal);

  /// Pas de wird de Ramadan cette année : on ne redemande pas.
  Future<void> decline(RamadanPeriod period) async {
    _state
      ..clear()
      ..['season'] = period.hYear
      ..['goal'] = 0;
    await _save();
  }

  /// Après la lecture de [indexes] dans le wird de Ramadan : la position
  /// passe après le dernier verset lu, et une khatma est comptée à la fin.
  Future<void> advance(
    QuranText text,
    Iterable<int> indexes, {
    DateTime? now,
  }) async {
    if (indexes.isEmpty) return;
    final last = indexes.reduce((a, b) => a > b ? a : b);
    if (last < position) return;
    // Point de départ du jour, pour l'objectif du jour.
    final key = _dayKey(now ?? DateTime.now());
    if (_state['day'] != key) {
      _state['day'] = key;
      _state['dayPos'] = position;
      _state['dayDone'] = completed;
    }
    var next = last + 1;
    if (next >= text.verseCount) {
      next = 0;
      _state['done'] = completed + 1;
    }
    _state['pos'] = next;
    await _save();
  }

  /// Versets lus dans le wird de Ramadan.
  int versesRead(QuranText text) => completed * text.verseCount + position;

  /// Khatmas faites (avec décimales).
  double khatmasDone(QuranText text) => versesRead(text) / text.verseCount;

  /// Objectif du jour en pages (pour finir les khatmas visées d'ici la fin
  /// de [period], calculé depuis le point de départ du jour) et pages déjà
  /// lues aujourd'hui dans le wird de Ramadan.
  ({double goal, double read}) today(
    QuranText text,
    RamadanPeriod period,
    DateTime now,
  ) {
    final total = remainingPages(text, 0);
    double readAt(int done, int pos) =>
        done * total + total - remainingPages(text, pos);
    final sameDay = _state['day'] == _dayKey(now);
    final startRead = sameDay
        ? readAt(
            (_state['dayDone'] as int?) ?? completed,
            (_state['dayPos'] as int?) ?? position,
          )
        : readAt(completed, position);
    final left = goal * total - startRead;
    final goalToday = left <= 0
        ? 0.0
        : khatmaDailyPages(remainingPages: left, today: now, end: period.end);
    return (goal: goalToday, read: readAt(completed, position) - startRead);
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Pages par jour pour [goal] khatmas en partant de zéro aujourd'hui.
  static double previewPages(
    QuranText text,
    RamadanPeriod period,
    int goal,
    DateTime today,
  ) => khatmaDailyPages(
    remainingPages: goal * remainingPages(text, 0),
    today: today,
    end: period.end,
  );

  /// Efface le wird d'un Ramadan que [toCome] dit encore à venir (commencé
  /// pendant l'ancien mode test).
  Future<void> clearIfToCome(bool Function(int hYear) toCome) async {
    final year = season;
    if (year == null || !toCome(year)) return;
    _state.clear();
    await _save();
  }

  Future<void> _save() async {
    await _store.record(_key).put(_db, _state);
    notifyListeners();
  }
}

late RamadanWird ramadanWird;

/// Ramadan en cours aujourd'hui, avec le décalage des réglages.
RamadanPeriod? currentRamadan([DateTime? now]) =>
    ramadanPeriod(now ?? DateTime.now(), appSettings.hijriAdjust);
