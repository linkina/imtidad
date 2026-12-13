import '../challenges/challenges.dart';
import '../challenges/dhikr_challenges.dart';
import '../hifz/hifz_store.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_store.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';

/// Période de « Mon avancement ».
enum ProgressPeriod { all, years3, years2, year1, months3 }

DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

/// Premier jour compté pour [period] : jamais avant le début d'utilisation.
DateTime periodStart(ProgressPeriod period, DateTime today, DateTime start) {
  final t = _date(today);
  final from = switch (period) {
    ProgressPeriod.all => start,
    ProgressPeriod.years3 => DateTime(t.year - 3, t.month, t.day),
    ProgressPeriod.years2 => DateTime(t.year - 2, t.month, t.day),
    ProgressPeriod.year1 => DateTime(t.year - 1, t.month, t.day),
    ProgressPeriod.months3 => DateTime(t.year, t.month - 3, t.day),
  };
  return from.isBefore(start) ? _date(start) : _date(from);
}

/// Ancienneté en années et mois entiers.
(int, int) seniority(DateTime start, DateTime today) {
  var months = (today.year - start.year) * 12 + today.month - start.month;
  if (today.day < start.day) months--;
  if (months < 0) months = 0;
  return (months ~/ 12, months % 12);
}

/// Premier jour d'utilisation : la date notée à la première ouverture, ou
/// un jour d'activité plus ancien s'il y en a un.
DateTime firstDay(
  DateTime start,
  WirdStore wird,
  HifzStore hifz,
  SiyamStore siyam,
) {
  var first = _date(start);
  for (final d in [
    ...wird.history.keys,
    ...hifz.history.keys,
    ...siyam.history.keys,
  ]) {
    if (d.isBefore(first)) first = d;
  }
  return first;
}

/// Jours actifs : au moins une activité ce jour-là (wird lu, hifz appris,
/// révisé ou quiz, séance d'adhkar, jour jeûné).
Set<DateTime> activeDays(
  WirdStore wird,
  HifzStore hifz,
  AdhkarStore adhkar,
  SiyamStore siyam,
) => {
  for (final e in wird.history.entries)
    if (e.value.verses > 0) _date(e.key),
  for (final e in hifz.history.entries)
    if (e.value.learned > 0 || e.value.reviewed > 0 || e.value.quiz > 0)
      _date(e.key),
  for (final d in adhkar.history.keys) _date(d),
  for (final d in siyam.history.keys) _date(d),
};

/// Jours actifs à atteindre pour chaque niveau : le niveau dépend de la
/// régularité, pas du nombre de hasanat.
const regularityThresholds = [0, 7, 30, 60, 120, 240, 365, 730, 1095];

/// Niveau de régularité pour [days] jours actifs.
class RegularityLevel {
  RegularityLevel(this.days)
    : level = regularityThresholds.lastIndexWhere((t) => days >= t) + 1;

  final int days;

  /// De 1 à [regularityThresholds].length.
  final int level;

  bool get isMax => level >= regularityThresholds.length;

  /// Jours actifs du niveau suivant (null au dernier niveau).
  int? get nextAt => isMax ? null : regularityThresholds[level];

  /// Avancement vers le niveau suivant, de 0 à 1.
  double get ratio {
    if (isMax) return 1;
    final from = regularityThresholds[level - 1];
    return (days - from) / (nextAt! - from);
  }
}

bool _inRange(DateTime d, DateTime from, DateTime to) =>
    !d.isBefore(from) && !d.isAfter(to);

class WirdReport {
  int verses = 0;
  int readingDays = 0;
  int longestStreak = 0;
  int seconds = 0;
  int hasanat = 0;
  int khatmas = 0;
}

class HifzReport {
  int memorized = 0;
  int total = 0;
  int learned = 0;
  double monthlyPace = 0;
  int quiz = 0;
  int quizOk = 0;
  int tasmi3 = 0;

  /// Mots vérifiés et erreurs en tasmi3 (détection en direct).
  int tasmi3Words = 0;
  int tasmi3Errors = 0;

  /// Taux d'erreurs en tasmi3, en pourcentage, ou null sans données.
  double? get tasmi3ErrorRate =>
      tasmi3Words == 0 ? null : tasmi3Errors * 100 / tasmi3Words;
}

class SiyamReport {
  int fasts = 0;
  int mondayThursday = 0;
  int whiteDays = 0;
  int qadaRemaining = 0;
}

class ChallengesReport {
  int kahfFridays = 0;
  int mulkNights = 0;
  int hifzWeeks = 0;
  int hifzDays = 0;
  int fasting = 0;
  int kursiDays = 0;
  int salawatFridays = 0;

  int get total =>
      kahfFridays +
      mulkNights +
      hifzWeeks +
      hifzDays +
      fasting +
      kursiDays +
      salawatFridays;
}

WirdReport wirdReport(WirdStore store, DateTime from, DateTime to) {
  final r = WirdReport();
  for (final e in store.history.entries) {
    if (!_inRange(e.key, from, to)) continue;
    final d = e.value;
    r.verses += d.verses;
    r.seconds += d.seconds;
    r.hasanat += d.hasanat;
    if (d.verses > 0) r.readingDays++;
  }
  var run = 0;
  for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
    if (store.reachedOn(d)) {
      run++;
      if (run > r.longestStreak) r.longestStreak = run;
    } else if (!store.isPaused(d)) {
      // Un jour en pause ne casse pas la série.
      run = 0;
    }
  }
  r.khatmas = Riwaya.values.fold(0, (n, x) => n + store.khatmas(x));
  return r;
}

HifzReport hifzReport(
  HifzStore store,
  Riwaya riwaya,
  int totalVerses,
  DateTime from,
  DateTime to,
) {
  final r = HifzReport()
    ..memorized = store.memorizedCount(riwaya)
    ..total = totalVerses;
  for (final e in store.history.entries) {
    if (!_inRange(e.key, from, to)) continue;
    r.learned += e.value.learned;
    r.quiz += e.value.quiz;
    r.quizOk += e.value.quizOk;
  }
  for (final e in store.tasmi3History.entries) {
    if (_inRange(e.key, from, to)) r.tasmi3 += e.value;
  }
  for (final e in store.tasmi3Words.entries) {
    if (!_inRange(e.key, from, to)) continue;
    r.tasmi3Words += e.value.$1;
    r.tasmi3Errors += e.value.$2;
  }
  final months = (to.difference(from).inDays + 1) / 30.44;
  r.monthlyPace = r.learned / (months < 1 ? 1 : months);
  return r;
}

class AdhkarReport {
  int morning = 0;
  int evening = 0;
  int both = 0;
}

/// Séances d'adhkar faites pendant la période.
AdhkarReport adhkarReport(AdhkarStore store, DateTime from, DateTime to) {
  final r = AdhkarReport();
  for (final e in store.history.entries) {
    if (!_inRange(e.key, from, to)) continue;
    if (e.value.contains(AdhkarMoment.morning)) r.morning++;
    if (e.value.contains(AdhkarMoment.evening)) r.evening++;
    if (e.value.length == AdhkarMoment.values.length) r.both++;
  }
  return r;
}

SiyamReport siyamReport(SiyamStore store, DateTime from, DateTime to) {
  final r = SiyamReport()..qadaRemaining = store.qadaRemaining;
  for (final e in store.history.entries) {
    if (!_inRange(e.key, from, to)) continue;
    r.fasts++;
    if (e.value == FastKind.mondayThursday) r.mondayThursday++;
    if (e.value == FastKind.bid) r.whiteDays++;
  }
  return r;
}

/// Défis réussis pendant la période, recalculés d'après les lectures,
/// le hifz et les jours jeûnés enregistrés.
ChallengesReport challengesReport({
  required WirdStore wird,
  required HifzStore hifz,
  required SiyamStore siyam,
  required Map<Riwaya, QuranText> texts,
  required int hijriAdjust,
  required DateTime from,
  required DateTime to,
  DhikrChallengeStore? dhikr,
}) {
  final r = ChallengesReport();
  if (dhikr != null) {
    r.kursiDays = dhikr.kursiFullDays
        .where((d) => _inRange(d, from, to))
        .length;
    r.salawatFridays = dhikr.salawatFridays
        .where((d) => _inRange(d, from, to))
        .length;
  }
  bool readSura(ChallengeId id, List<DateTime> days) {
    for (final e in texts.entries) {
      if (challengeProgress(id, wird, e.key, e.value, days).done) return true;
    }
    return false;
  }

  for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
    if (d.weekday == DateTime.friday &&
        readSura(ChallengeId.kahf, [d.subtract(const Duration(days: 1)), d])) {
      r.kahfFridays++;
    }
    if (readSura(ChallengeId.mulk, [d])) r.mulkNights++;
    if ((hifz.day(d)?.goodPages ?? 0) + 1e-9 >= hifzDayGoalPages) r.hifzDays++;
    if (d.weekday == DateTime.sunday || d == to) {
      final monday = d.subtract(Duration(days: d.weekday - 1));
      if (hifz.learnedBetween(monday, d) >= hifzWeekGoal) r.hifzWeeks++;
    }
  }

  // Jeûnes : Shawwal (6 jours), Arafa (9 Dhul-Hijja), Achoura (9 et 10
  // Muharram), par année hégirienne.
  final byYear = <int, Map<(int, int), int>>{};
  for (final d in siyam.history.keys) {
    if (!_inRange(d, from, to)) continue;
    final h = hijriOf(d, hijriAdjust);
    final m = byYear.putIfAbsent(h.hYear, () => {});
    m[(h.hMonth, h.hDay)] = 1;
  }
  for (final m in byYear.values) {
    final shawwal = m.keys.where((k) => k.$1 == 10 && k.$2 >= 2).length;
    if (shawwal >= 6) r.fasting++;
    if (m.containsKey((12, 9))) r.fasting++;
    if (m.containsKey((1, 9)) && m.containsKey((1, 10))) r.fasting++;
  }
  return r;
}

/// Versets lus et versets appris pour chacun des [days] derniers jours.
List<(DateTime, int, int)> lastDays(
  WirdStore wird,
  HifzStore hifz,
  DateTime today, {
  int days = 7,
}) => [
  for (var k = days - 1; k >= 0; k--)
    () {
      final d = DateTime(today.year, today.month, today.day - k);
      return (d, wird.day(d)?.verses ?? 0, hifz.day(d)?.learned ?? 0);
    }(),
];

/// Versets lus par mois, de [from] à [to] (au plus les 12 derniers mois).
List<(DateTime, int)> monthlyVerses(
  WirdStore wird,
  DateTime from,
  DateTime to,
) {
  var first = DateTime(from.year, from.month);
  final last = DateTime(to.year, to.month);
  final limit = DateTime(last.year, last.month - 11);
  if (first.isBefore(limit)) first = limit;
  final totals = <DateTime, int>{};
  for (final e in wird.history.entries) {
    if (!_inRange(e.key, from, to)) continue;
    final m = DateTime(e.key.year, e.key.month);
    totals[m] = (totals[m] ?? 0) + e.value.verses;
  }
  return [
    for (var m = first; !m.isAfter(last); m = DateTime(m.year, m.month + 1))
      (m, totals[m] ?? 0),
  ];
}
