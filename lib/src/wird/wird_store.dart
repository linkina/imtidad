import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/text_tools.dart';

/// Unité de l'objectif quotidien.
enum WirdUnit { pages, hizb, juz, verses }

/// Période des statistiques.
enum StatsPeriod { today, week, month, all }

class WirdTotals {
  int verses = 0;
  double pages = 0;
  int seconds = 0;
  int hasanat = 0;
}

/// Lecture d'une journée.
class WirdDay {
  WirdDay({
    Map<Riwaya, Set<int>>? read,
    this.verses = 0,
    this.pages = 0,
    this.juz = 0,
    this.hasanat = 0,
    this.seconds = 0,
    this.goalUnit,
    this.goal,
  }) : read = read ?? {for (final r in Riwaya.values) r: <int>{}};

  /// Versets lus (index globaux) par riwaya.
  final Map<Riwaya, Set<int>> read;
  int verses;

  /// Pages lues : chaque verset compte pour une part de sa page.
  double pages;

  /// Juz' lus : part des lettres du Coran, multipliée par 30.
  double juz;

  /// Estimation (10 par lettre), affichée comme motivation seulement.
  int hasanat;

  /// Temps de lecture, en secondes.
  int seconds;

  /// Objectif en vigueur ce jour-là (le planificateur de khatma le change
  /// chaque jour) : un jour passé garde l'objectif qu'il avait.
  WirdUnit? goalUnit;
  double? goal;

  double amountIn(WirdUnit unit) => switch (unit) {
    WirdUnit.pages => pages,
    WirdUnit.hizb => juz * 2,
    WirdUnit.juz => juz,
    WirdUnit.verses => verses.toDouble(),
  };

  Map<String, Object?> toMap() => {
    for (final r in Riwaya.values) r.name: read[r]!.toList()..sort(),
    'verses': verses,
    'pages': pages,
    'juz': juz,
    'hasanat': hasanat,
    'seconds': seconds,
    if (goalUnit != null) 'goalUnit': goalUnit!.name,
    if (goal != null) 'goal': goal,
  };

  static WirdDay fromMap(Map<String, Object?> m) => WirdDay(
    read: {
      for (final r in Riwaya.values)
        r: {for (final i in (m[r.name] as List?) ?? const []) i as int},
    },
    verses: (m['verses'] as int?) ?? 0,
    pages: (m['pages'] as num?)?.toDouble() ?? 0,
    juz: (m['juz'] as num?)?.toDouble() ?? 0,
    hasanat: (m['hasanat'] as int?) ?? 0,
    seconds: (m['seconds'] as int?) ?? 0,
    goalUnit: WirdUnit.values.where((u) => u.name == m['goalUnit']).firstOrNull,
    goal: (m['goal'] as num?)?.toDouble(),
  );
}

/// Objectif, position et journal de lecture du wird, dans la base locale.
class WirdStore extends ChangeNotifier {
  WirdStore._(this._db, this._state, this._days, this._clock);

  final Database _db;
  final Map<String, Object?> _state;
  final Map<String, WirdDay> _days;
  final DateTime Function() _clock;

  static final _stateStore = stringMapStoreFactory.store('wird_state');
  static final _dayStore = stringMapStoreFactory.store('wird_days');
  static const _stateKey = 'state';

  static Future<WirdStore> open(
    Database db, {
    DateTime Function()? clock,
  }) async {
    final state = Map<String, Object?>.of(
      await _stateStore.record(_stateKey).get(db) ?? const {},
    );
    final days = <String, WirdDay>{
      for (final r in await _dayStore.find(db)) r.key: WirdDay.fromMap(r.value),
    };
    return WirdStore._(db, state, days, clock ?? DateTime.now);
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ---- Objectif ----

  WirdUnit get unit => WirdUnit.values.firstWhere(
    (u) => u.name == _state['unit'],
    orElse: () => WirdUnit.pages,
  );

  /// Quantité par jour dans [unit] (2 pages par défaut).
  double get amount => (_state['amount'] as num?)?.toDouble() ?? 2;

  /// Objectif choisi à la main : il remplace le planificateur de khatma.
  Future<void> setGoal(WirdUnit unit, double amount) async {
    _clearPlan();
    _state['unit'] = unit.name;
    _state['amount'] = amount <= 0 ? 1 : amount;
    await _saveState();
  }

  // ---- Planificateur de khatma ----

  /// Date à laquelle finir la khatma, ou null sans planificateur.
  DateTime? get planEnd {
    final s = _state['plan_end'] as String?;
    return s == null ? null : DateTime.parse(s);
  }

  /// Riwaya de la khatma planifiée.
  Riwaya? get planRiwaya =>
      Riwaya.values.where((r) => r.name == _state['plan_riwaya']).firstOrNull;

  /// Khatma planifiée terminée (une khatma a été comptée depuis le début du
  /// plan).
  bool get planDone {
    final r = planRiwaya;
    final start = _state['plan_khatmas'] as int?;
    return r != null && start != null && khatmas(r) > start;
  }

  /// Jours restants jusqu'à [planEnd], aujourd'hui compris (0 si dépassé).
  int get planDaysLeft {
    final end = planEnd;
    if (end == null) return 0;
    return khatmaDaysLeft(_clock(), end);
  }

  /// Lance le planificateur : finir la khatma de [riwaya] le jour [end].
  /// L'objectif passe en pages par jour, calculé par [refreshPlan].
  Future<void> setPlan(Riwaya riwaya, DateTime end, QuranText text) async {
    _state['plan_end'] = dayKey(end);
    _state['plan_riwaya'] = riwaya.name;
    _state['plan_khatmas'] = khatmas(riwaya);
    _state.remove('plan_day');
    await refreshPlan(text);
  }

  /// L'objectif du planificateur n'a pas encore été calculé aujourd'hui.
  bool get planNeedsRefresh =>
      planEnd != null &&
      planRiwaya != null &&
      !planDone &&
      planDaysLeft > 0 &&
      _state['plan_day'] != dayKey(_clock());

  Future<void> clearPlan() async {
    _clearPlan();
    await _saveState();
  }

  void _clearPlan() {
    for (final k in ['plan_end', 'plan_riwaya', 'plan_khatmas', 'plan_day']) {
      _state.remove(k);
    }
  }

  /// Recalcule une fois par jour l'objectif du planificateur : pages qui
  /// restent jusqu'à la fin du Coran, réparties sur les jours restants.
  /// [text] est le texte de [planRiwaya].
  Future<void> refreshPlan(QuranText text) async {
    final end = planEnd;
    final riwaya = planRiwaya;
    if (end == null || riwaya == null || planDone) return;
    final today = dayKey(_clock());
    if (_state['plan_day'] == today) return;
    // Date dépassée : l'objectif reste tel quel, l'écran propose une
    // nouvelle date.
    if (khatmaDaysLeft(_clock(), end) == 0) return;
    // Ce qui a déjà été lu aujourd'hui fait partie de l'objectif du jour.
    final remaining = remainingPages(text, position(riwaya)) + this.today.pages;
    _state['unit'] = WirdUnit.pages.name;
    _state['amount'] = khatmaDailyPages(
      remainingPages: remaining,
      today: _clock(),
      end: end,
    );
    _state['plan_day'] = today;
    await _saveState();
  }

  // ---- Position et khatma ----

  /// Index global du prochain verset à lire dans [riwaya].
  int position(Riwaya riwaya) => (_state['pos_${riwaya.name}'] as int?) ?? 0;

  /// Khatmas terminées dans [riwaya].
  int khatmas(Riwaya riwaya) => (_state['khatmas_${riwaya.name}'] as int?) ?? 0;

  Future<void> setPosition(Riwaya riwaya, int index) async {
    _state['pos_${riwaya.name}'] = index;
    await _saveState();
  }

  // ---- Journal ----

  WirdDay get today => _days[dayKey(_clock())] ?? WirdDay();

  WirdDay? day(DateTime d) => _days[dayKey(d)];

  /// Tous les jours enregistrés (pour « Mon avancement »).
  Map<DateTime, WirdDay> get history => {
    for (final e in _days.entries) DateTime.parse(e.key): e.value,
  };

  // ---- Rappels ----

  bool get remind => _state['remind'] == true;
  int get remindMinutes => (_state['remindMinutes'] as int?) ?? 8 * 60;

  /// Rappel du soir si l'objectif du jour n'est pas atteint.
  bool get remindStreak => _state['remindStreak'] == true;
  int get streakMinutes => (_state['streakMinutes'] as int?) ?? 21 * 60;

  Future<void> setReminders({
    bool? remind,
    int? remindMinutes,
    bool? remindStreak,
    int? streakMinutes,
  }) async {
    if (remind != null) _state['remind'] = remind;
    if (remindMinutes != null) _state['remindMinutes'] = remindMinutes;
    if (remindStreak != null) _state['remindStreak'] = remindStreak;
    if (streakMinutes != null) _state['streakMinutes'] = streakMinutes;
    await _saveState();
  }

  double get todayAmount => today.amountIn(unit);

  /// Progression du jour, de 0 à 1.
  double get todayRatio {
    final r = todayAmount / amount;
    return r >= 1 - 1e-9 ? 1 : r.clamp(0, 1).toDouble();
  }

  /// Objectif atteint ce jour-là : avec l'objectif du jour pour un jour
  /// passé, l'objectif actuel pour aujourd'hui.
  bool _reached(WirdDay? d, DateTime date) {
    if (d == null) return false;
    final isToday = dayKey(date) == dayKey(_clock());
    final u = isToday ? unit : (d.goalUnit ?? unit);
    final goal = isToday ? amount : (d.goal ?? amount);
    return d.amountIn(u) >= goal - 1e-9;
  }

  /// Écrit le jour [key] avec l'objectif en vigueur.
  Future<void> _putDay(String key, WirdDay day) async {
    day
      ..goalUnit = unit
      ..goal = amount;
    await _dayStore.record(key).put(_db, day.toMap());
  }

  /// Au moins un verset lu ce jour-là (la série suit la lecture, pas
  /// l'objectif, choix de Sarah).
  bool readOn(DateTime d) => (day(d)?.verses ?? 0) > 0;

  /// Jours consécutifs avec au moins un verset lu, en comptant aujourd'hui
  /// s'il y a déjà une lecture, sinon à partir d'hier. Un jour en pause ne
  /// casse pas la série et ne la fait pas monter. L'objectif du jour n'y
  /// joue aucun rôle : le changer ne casse pas la série.
  int get streak => streakDates.length;

  /// Les jours lus qui comptent dans [streak], du plus récent au plus
  /// ancien (les jours en pause n'y sont pas).
  List<DateTime> get streakDates {
    final now = _clock();
    var d = DateTime(now.year, now.month, now.day);
    if (!readOn(d)) d = DateTime(d.year, d.month, d.day - 1);
    final dates = <DateTime>[];
    // Pas plus loin que le premier jour enregistré (pauses en série).
    final first = _days.keys.isEmpty
        ? d
        : DateTime.parse(
            _days.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
          );
    while (!d.isBefore(first)) {
      if (readOn(d)) {
        dates.add(d);
      } else if (!isPaused(d)) {
        break;
      }
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return dates;
  }

  // ---- Pause de la série ----

  /// Nombre de jours passés qu'on peut encore mettre en pause.
  static const pauseWindow = 7;

  Set<String> get _paused => {
    for (final k in (_state['paused'] as List? ?? const [])) '$k',
  };

  /// Jour excusé (voyage, maladie…) : il ne casse pas la série.
  bool isPaused(DateTime d) => _paused.contains(dayKey(d));

  /// Jours qu'on peut mettre en pause : aujourd'hui et les
  /// [pauseWindow] jours d'avant, sauf ceux où il y a eu une lecture.
  List<DateTime> get pausableDays {
    final now = _clock();
    return [
      for (var i = 0; i <= pauseWindow; i++)
        DateTime(now.year, now.month, now.day - i),
    ].where((d) => !readOn(d)).toList();
  }

  Future<void> setPaused(DateTime d, bool paused) async {
    final keys = _paused;
    final key = dayKey(d);
    if (paused) {
      keys.add(key);
    } else {
      keys.remove(key);
    }
    // On ne garde que l'année écoulée.
    final now = _clock();
    final limit = dayKey(DateTime(now.year - 1, now.month, now.day));
    _state['paused'] = (keys.where((k) => k.compareTo(limit) >= 0).toList()
      ..sort());
    await _saveState();
  }

  int get totalHasanat => _days.values.fold(0, (n, d) => n + d.hasanat);

  /// Ajoute du temps de lecture à aujourd'hui.
  Future<void> addReadingTime(Duration d) async {
    if (d.inSeconds <= 0) return;
    final key = dayKey(_clock());
    final day = _days.putIfAbsent(key, WirdDay.new);
    day.seconds += d.inSeconds;
    await _putDay(key, day);
    notifyListeners();
  }

  /// Objectif atteint le jour [d] ?
  bool reachedOn(DateTime d) => _reached(day(d), d);

  /// Totaux sur une période.
  WirdTotals totals(StatsPeriod period) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    bool inPeriod(DateTime d) => switch (period) {
      StatsPeriod.today => d == today,
      StatsPeriod.week =>
        !d.isAfter(today) && d.isAfter(today.subtract(const Duration(days: 7))),
      StatsPeriod.month => d.year == today.year && d.month == today.month,
      StatsPeriod.all => true,
    };
    final t = WirdTotals();
    _days.forEach((key, d) {
      final parts = key.split('-').map(int.parse).toList();
      if (!inPeriod(DateTime(parts[0], parts[1], parts[2]))) return;
      t.verses += d.verses;
      t.pages += d.pages;
      t.seconds += d.seconds;
      t.hasanat += d.hasanat;
    });
    return t;
  }

  /// Affichage du wird et des défis : verset par verset (par défaut) ou
  /// page du mushaf.
  bool get versePerVerse => _state['display'] != 'page';

  Future<void> setVersePerVerse(bool v) async {
    _state['display'] = v ? 'verse' : 'page';
    await _saveState();
  }

  final _lettersTotal = <Riwaya, int>{};

  /// Note les versets [indexes] comme lus aujourd'hui dans [riwaya].
  /// Si [advance] est vrai, la position du wird passe après le dernier
  /// verset lu, et une khatma est comptée quand on atteint la fin.
  Future<void> recordRead(
    Riwaya riwaya,
    QuranText text,
    Iterable<int> indexes, {
    bool advance = true,
    DateTime? on,
  }) async {
    final list = indexes.toList()..sort();
    if (list.isEmpty) return;
    final total = _lettersTotal.putIfAbsent(
      riwaya,
      () => text.allVerses.fold(0, (n, v) => n + letterCount(v.text)),
    );
    final key = dayKey(on ?? _clock());
    final d = _days.putIfAbsent(key, WirdDay.new);
    final set = d.read[riwaya]!;
    for (final i in list) {
      if (!set.add(i)) continue;
      final v = text.allVerses[i];
      final letters = letterCount(v.text);
      d.verses++;
      d.pages += 1 / text.versesOnPage(v.page).length;
      d.juz += letters / total * 30;
      d.hasanat += letters * 10;
    }
    await _putDay(key, d);
    if (advance) {
      var next = list.last + 1;
      if (next >= text.allVerses.length) {
        next = 0;
        _state['khatmas_${riwaya.name}'] = khatmas(riwaya) + 1;
      }
      _state['pos_${riwaya.name}'] = next;
      await _saveState();
    } else {
      notifyListeners();
    }
  }

  /// Versets de [indexes] déjà comptés le jour [on] (saisie manuelle :
  /// un verset n'est jamais compté deux fois le même jour).
  int alreadyCounted(Riwaya riwaya, DateTime on, Iterable<int> indexes) {
    final set = _days[dayKey(on)]?.read[riwaya];
    if (set == null) return 0;
    return indexes.toSet().where(set.contains).length;
  }

  Future<void> _saveState() async {
    await _stateStore.record(_stateKey).put(_db, _state);
    notifyListeners();
  }
}

late WirdStore wirdStore;

/// Recalcule l'objectif du planificateur de khatma s'il ne l'a pas encore
/// été aujourd'hui (au lancement et à l'ouverture de l'onglet Wird).
Future<void> refreshKhatmaPlan() async {
  final riwaya = wirdStore.planRiwaya;
  if (riwaya == null || !wirdStore.planNeedsRefresh) return;
  await wirdStore.refreshPlan(await quranRepository.load(riwaya));
}

/// Pages du mushaf qui restent à lire à partir du verset [position] : chaque
/// verset compte pour une part de sa page, comme dans le journal.
double remainingPages(QuranText text, int position) {
  var pages = 0.0;
  for (var i = position; i < text.allVerses.length; i++) {
    pages += 1 / text.versesOnPage(text.allVerses[i].page).length;
  }
  return pages;
}

/// Jours de [today] à [end] compris (0 si [end] est passé).
int khatmaDaysLeft(DateTime today, DateTime end) {
  final a = DateTime.utc(today.year, today.month, today.day);
  final b = DateTime.utc(end.year, end.month, end.day);
  final n = b.difference(a).inDays + 1;
  return n < 0 ? 0 : n;
}

/// Pages par jour pour finir [remainingPages] le jour [end] : arrondi à la
/// page entière supérieure (les pages s'affichent sans virgule), au moins 1.
double khatmaDailyPages({
  required double remainingPages,
  required DateTime today,
  required DateTime end,
}) {
  final days = khatmaDaysLeft(today, end);
  final perDay = remainingPages / (days == 0 ? 1 : days);
  final pages = (perDay - 1e-6).ceilToDouble();
  return pages < 1 ? 1 : pages;
}
