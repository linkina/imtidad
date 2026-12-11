import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/text_tools.dart';

/// Unité de l'objectif quotidien.
enum WirdUnit { pages, hizb, juz, verses }

/// Lecture d'une journée.
class WirdDay {
  WirdDay({
    Map<Riwaya, Set<int>>? read,
    this.verses = 0,
    this.pages = 0,
    this.juz = 0,
    this.hasanat = 0,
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

  Future<void> setGoal(WirdUnit unit, double amount) async {
    _state['unit'] = unit.name;
    _state['amount'] = amount <= 0 ? 1 : amount;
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

  double get todayAmount => today.amountIn(unit);

  /// Progression du jour, de 0 à 1.
  double get todayRatio {
    final r = todayAmount / amount;
    return r >= 1 - 1e-9 ? 1 : r.clamp(0, 1).toDouble();
  }

  bool _reached(WirdDay? d) => d != null && d.amountIn(unit) >= amount - 1e-9;

  /// Jours consécutifs avec l'objectif atteint, en comptant aujourd'hui
  /// s'il est déjà atteint, sinon à partir d'hier.
  int get streak {
    var d = _clock();
    if (!_reached(day(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (_reached(day(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  int get totalHasanat => _days.values.fold(0, (n, d) => n + d.hasanat);

  final _lettersTotal = <Riwaya, int>{};

  /// Note les versets [indexes] comme lus aujourd'hui dans [riwaya].
  /// Si [advance] est vrai, la position du wird passe après le dernier
  /// verset lu, et une khatma est comptée quand on atteint la fin.
  Future<void> recordRead(
    Riwaya riwaya,
    QuranText text,
    Iterable<int> indexes, {
    bool advance = true,
  }) async {
    final list = indexes.toList()..sort();
    if (list.isEmpty) return;
    final total = _lettersTotal.putIfAbsent(
      riwaya,
      () => text.allVerses.fold(0, (n, v) => n + letterCount(v.text)),
    );
    final key = dayKey(_clock());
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
    await _dayStore.record(key).put(_db, d.toMap());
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

  Future<void> _saveState() async {
    await _stateStore.record(_stateKey).put(_db, _state);
    notifyListeners();
  }
}

late WirdStore wirdStore;
