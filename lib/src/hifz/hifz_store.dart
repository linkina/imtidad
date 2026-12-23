import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';

/// Ordre d'apprentissage des sourates.
enum HifzOrder {
  /// D'Al-Fatiha vers An-Nas.
  forward,

  /// Des dernières sourates (Juz' Amma) vers Al-Baqara, chaque sourate
  /// apprise du début à la fin.
  backward,
}

/// Note donnée après la révision d'un passage.
enum HifzGrade { good, hesitant, again }

/// Activité d'un jour, pour le calendrier du hifz.
enum HifzActivity { none, learned, reviewed, both }

/// Intervalles de révision (en jours) selon la boîte du verset : un verset
/// bien su monte d'une boîte et revient plus tard, un verset à revoir
/// retombe dans la première boîte.
const hifzIntervals = [1, 2, 4, 7, 15, 30, 60];

/// Un verset mémorisé.
class HifzCard {
  HifzCard({
    required this.box,
    required this.due,
    required this.learned,
    this.recited = false,
  });

  factory HifzCard.fromMap(Map<String, Object?> m) => HifzCard(
    box: (m['box'] as int?) ?? 1,
    due: DateTime.parse(m['due']! as String),
    learned: DateTime.parse(m['learned']! as String),
    recited: m['recited'] == true,
  );

  /// Boîte de révision, de 1 à [hifzIntervals].length.
  int box;

  /// Jour où le verset revient en révision.
  DateTime due;

  /// Jour où le verset a été mémorisé (ou ajouté comme déjà su).
  DateTime learned;

  /// Entré en révision par un tasmi3, sans compter comme nouveau verset
  /// mémorisé tant que l'élève ne l'a pas dit.
  bool recited;

  Map<String, Object?> toMap() => {
    'box': box,
    'due': HifzStore.dayKey(due),
    'learned': HifzStore.dayKey(learned),
    if (recited) 'recited': true,
  };
}

/// Chiffres d'un jour de hifz.
class HifzDay {
  HifzDay({
    this.learned = 0,
    this.reviewed = 0,
    this.reviewedPages = 0,
    this.goodPages = 0,
    this.quiz = 0,
    this.quizOk = 0,
  });

  factory HifzDay.fromMap(Map<String, Object?> m) => HifzDay(
    learned: (m['learned'] as int?) ?? 0,
    reviewed: (m['reviewed'] as int?) ?? 0,
    reviewedPages: (m['reviewedPages'] as num?)?.toDouble() ?? 0,
    goodPages: (m['goodPages'] as num?)?.toDouble() ?? 0,
    quiz: (m['quiz'] as int?) ?? 0,
    quizOk: (m['quizOk'] as int?) ?? 0,
  );

  /// Nouveaux versets mémorisés.
  int learned;

  /// Versets révisés.
  int reviewed;

  /// Pages révisées : chaque verset compte pour une part de sa page.
  double reviewedPages;

  /// Pages révisées notées « bien su » (défi « 2 pages sans faute »).
  double goodPages;
  int quiz;
  int quizOk;

  HifzActivity get activity => switch ((learned > 0, reviewed > 0)) {
    (true, true) => HifzActivity.both,
    (true, false) => HifzActivity.learned,
    (false, true) => HifzActivity.reviewed,
    _ => HifzActivity.none,
  };

  Map<String, Object?> toMap() => {
    'learned': learned,
    'reviewed': reviewed,
    'reviewedPages': reviewedPages,
    'goodPages': goodPages,
    'quiz': quiz,
    'quizOk': quizOk,
  };
}

/// Une erreur de quiz ou de révision, qui revient jusqu'à être corrigée.
class HifzError {
  HifzError({required this.index, required this.count, required this.last});

  final int index;
  final int count;
  final DateTime last;
}

/// Un tasmi3 gardé pour être revu et continué : les versets de [first] à
/// [last] (index globaux) et, en direct, les mots ratés.
class HifzRecitation {
  HifzRecitation({
    required this.id,
    required this.riwaya,
    required this.at,
    required this.first,
    required this.last,
    required this.next,
    required this.words,
    this.wrong = const {},
    this.helped = const {},
  });

  factory HifzRecitation.fromMap(String id, Map<String, Object?> m) {
    Set<int> ints(String k) => {
      for (final n in (m[k] as List?) ?? const []) (n as num).toInt(),
    };
    return HifzRecitation(
      id: id,
      riwaya: Riwaya.values.firstWhere(
        (r) => r.name == m['riwaya'],
        orElse: () => Riwaya.hafs,
      ),
      at: DateTime.parse(m['at']! as String),
      first: (m['first']! as num).toInt(),
      last: (m['last']! as num).toInt(),
      next: (m['next']! as num).toInt(),
      words: (m['words'] as num?)?.toInt() ?? 0,
      wrong: ints('wrong'),
      helped: ints('helped'),
    );
  }

  final String id;
  final Riwaya riwaya;
  final DateTime at;
  final int first;
  final int last;

  /// Premier verset pas encore récité en entier ([last] + 1 à la fin).
  final int next;

  /// Nombre de mots récités.
  final int words;

  /// Mots faux ou oubliés, et mots aidés (rang dans le passage).
  final Set<int> wrong;
  final Set<int> helped;

  bool get finished => next > last;

  Map<String, Object?> toMap() => {
    'riwaya': riwaya.name,
    'at': at.toIso8601String(),
    'first': first,
    'last': last,
    'next': next,
    'words': words,
    'wrong': wrong.toList()..sort(),
    'helped': helped.toList()..sort(),
  };
}

/// Plan du jour : nouvelle portion, révision récente, révision ancienne.
/// Chaque part est une liste de passages (versets consécutifs d'une même
/// sourate, en index globaux).
class HifzPlan {
  const HifzPlan({
    required this.sabaq,
    required this.sabqi,
    required this.manzil,
  });

  final List<int> sabaq;
  final List<List<int>> sabqi;
  final List<List<int>> manzil;

  bool get isEmpty => sabaq.isEmpty && sabqi.isEmpty && manzil.isEmpty;
  int get reviewCount => [...sabqi, ...manzil].fold(0, (n, p) => n + p.length);
}

/// Un verset appris depuis moins de [recentDays] jours est révisé dans le
/// sabqi (révision récente), sinon dans le manzil.
const recentDays = 30;

/// Découpe [indexes] en suites de versets qui se suivent dans le mushaf,
/// même d'une sourate à l'autre. Un passage choisi n'en a qu'une ; la
/// révision du jour en enchaîne souvent plusieurs.
List<List<int>> consecutiveRuns(List<int> indexes) {
  final out = <List<int>>[];
  for (final i in indexes) {
    if (out.isNotEmpty && out.last.last == i - 1) {
      out.last.add(i);
    } else {
      out.add([i]);
    }
  }
  return out;
}

/// Versets mémorisés, révisions, quiz et réglages du hifz, dans la base
/// locale. Les versets sont rangés par riwaya.
class HifzStore extends ChangeNotifier {
  HifzStore._(
    this._db,
    this._state,
    this._cards,
    this._days,
    this._errors,
    this._recitations,
    this._clock,
  );

  final Database _db;
  final Map<String, Object?> _state;
  final Map<Riwaya, Map<int, HifzCard>> _cards;
  final Map<String, HifzDay> _days;
  final Map<Riwaya, Map<int, HifzError>> _errors;
  final Map<String, HifzRecitation> _recitations;
  final DateTime Function() _clock;

  static final _stateStore = stringMapStoreFactory.store('hifz_state');
  static final _cardStore = stringMapStoreFactory.store('hifz_cards');
  static final _dayStore = stringMapStoreFactory.store('hifz_days');
  static final _errorStore = stringMapStoreFactory.store('hifz_errors');
  static final _recitationStore = stringMapStoreFactory.store(
    'hifz_recitations',
  );
  static const _stateKey = 'state';

  static Future<HifzStore> open(
    Database db, {
    DateTime Function()? clock,
  }) async {
    final state = Map<String, Object?>.of(
      await _stateStore.record(_stateKey).get(db) ?? const {},
    );
    final cards = {for (final r in Riwaya.values) r: <int, HifzCard>{}};
    for (final rec in await _cardStore.find(db)) {
      final (r, i) = _splitKey(rec.key);
      if (r != null) cards[r]![i] = HifzCard.fromMap(rec.value);
    }
    final days = {
      for (final rec in await _dayStore.find(db))
        rec.key: HifzDay.fromMap(rec.value),
    };
    final errors = {for (final r in Riwaya.values) r: <int, HifzError>{}};
    for (final rec in await _errorStore.find(db)) {
      final (r, i) = _splitKey(rec.key);
      if (r == null) continue;
      errors[r]![i] = HifzError(
        index: i,
        count: (rec.value['count'] as int?) ?? 1,
        last: DateTime.parse(rec.value['last']! as String),
      );
    }
    final recitations = {
      for (final rec in await _recitationStore.find(db))
        rec.key: HifzRecitation.fromMap(rec.key, rec.value),
    };
    return HifzStore._(
      db,
      state,
      cards,
      days,
      errors,
      recitations,
      clock ?? DateTime.now,
    );
  }

  static (Riwaya?, int) _splitKey(String key) {
    final parts = key.split(':');
    final r = Riwaya.values.where((r) => r.name == parts.first).firstOrNull;
    return (r, int.tryParse(parts.last) ?? 0);
  }

  static String _key(Riwaya r, int index) => '${r.name}:$index';

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime get today => _date(_clock());
  DateTime get now => _clock();

  // ---- Réglages ----

  bool isSetUp(Riwaya r) => _state['setup_${r.name}'] == true;

  int get newPerDay => (_state['newPerDay'] as int?) ?? 3;
  int get reviewPages => (_state['reviewPages'] as int?) ?? 2;

  HifzOrder get order => HifzOrder.values.firstWhere(
    (o) => o.name == _state['order'],
    orElse: () => HifzOrder.backward,
  );

  bool get reminder => _state['reminder'] == true;

  /// Heure du rappel de révision, en minutes depuis minuit.
  int get reminderMinutes => (_state['reminderMinutes'] as int?) ?? 20 * 60;

  Future<void> setRhythm({
    int? newPerDay,
    int? reviewPages,
    HifzOrder? order,
  }) async {
    if (newPerDay != null) _state['newPerDay'] = newPerDay.clamp(1, 50);
    if (reviewPages != null) _state['reviewPages'] = reviewPages.clamp(1, 40);
    if (order != null) _state['order'] = order.name;
    await _saveState();
  }

  Future<void> setReminder({bool? on, int? minutes}) async {
    if (on != null) _state['reminder'] = on;
    if (minutes != null) _state['reminderMinutes'] = minutes;
    await _saveState();
  }

  /// Récitations de mémoire (tasmi3) enregistrées, par jour.
  Map<DateTime, int> get tasmi3History => {
    for (final e in ((_state['tasmi3'] as Map?) ?? const {}).entries)
      DateTime.parse(e.key as String): e.value as int,
  };

  /// Mots vérifiés et erreurs en tasmi3 (détection en direct), par jour.
  Map<DateTime, (int, int)> get tasmi3Words => {
    for (final e in ((_state['tasmi3Words'] as Map?) ?? const {}).entries)
      DateTime.parse(e.key as String): (
        ((e.value as List)[0] as num).toInt(),
        ((e.value as List)[1] as num).toInt(),
      ),
  };

  /// Un tasmi3 terminé. Avec la détection en direct, [words] mots ont été
  /// vérifiés, dont [errors] faux, oubliés ou aidés.
  Future<void> recordTasmi3({int words = 0, int errors = 0}) async {
    final m = Map<String, Object?>.of(
      ((_state['tasmi3'] as Map?) ?? const {}).cast<String, Object?>(),
    );
    final k = dayKey(today);
    m[k] = ((m[k] as int?) ?? 0) + 1;
    _state['tasmi3'] = m;
    if (words > 0) {
      final w = Map<String, Object?>.of(
        ((_state['tasmi3Words'] as Map?) ?? const {}).cast<String, Object?>(),
      );
      final old = (w[k] as List?) ?? const [0, 0];
      w[k] = [
        (old[0] as num).toInt() + words,
        (old[1] as num).toInt() + errors,
      ];
      _state['tasmi3Words'] = w;
    }
    await _saveState();
  }

  /// Termine la configuration : [known] sont les versets déjà mémorisés.
  /// Leur première révision est étalée sur les jours qui viennent, au
  /// rythme de [reviewPages] pages par jour, pour ne pas tout réviser le
  /// lendemain.
  Future<void> completeSetup(
    Riwaya r,
    QuranText text,
    Iterable<int> known,
  ) async {
    await addKnown(r, text, known);
    _state['setup_${r.name}'] = true;
    await _saveState();
  }

  /// Ajoute des versets déjà sus (configuration ou saisie manuelle).
  Future<void> addKnown(Riwaya r, QuranText text, Iterable<int> known) async {
    final list = known.where((i) => !_cards[r]!.containsKey(i)).toList()
      ..sort();
    final t = today;
    var day = 1;
    var pages = 0.0;
    for (final i in list) {
      final card = HifzCard(
        box: 4,
        due: DateTime(t.year, t.month, t.day + day),
        learned: t,
      );
      _cards[r]![i] = card;
      pages += _pageShare(text, i);
      if (pages >= reviewPages) {
        pages = 0;
        day++;
      }
    }
    await _db.transaction((txn) async {
      for (final i in list) {
        await _cardStore.record(_key(r, i)).put(txn, _cards[r]![i]!.toMap());
      }
    });
    notifyListeners();
  }

  /// Oublie des versets (retirés de la liste des versets mémorisés).
  Future<void> forget(Riwaya r, Iterable<int> indexes) async {
    final gone = indexes.where((i) => _cards[r]!.remove(i) != null).toList();
    await _db.transaction((txn) async {
      for (final i in gone) {
        await _cardStore.record(_key(r, i)).delete(txn);
      }
    });
    notifyListeners();
  }

  // ---- Versets mémorisés ----

  Map<int, HifzCard> cards(Riwaya r) => Map.unmodifiable(_cards[r]!);
  bool isMemorized(Riwaya r, int index) => _cards[r]!.containsKey(index);
  int memorizedCount(Riwaya r) => _cards[r]!.length;

  /// Versets appris (nouveaux, hors versets déjà sus) pendant le mois.
  int learnedInMonth(int year, int month) => _days.entries
      .where((e) {
        final d = DateTime.parse(e.key);
        return d.year == year && d.month == month;
      })
      .fold(0, (n, e) => n + e.value.learned);

  /// Nouveaux versets appris du jour [from] au jour [to] inclus.
  int learnedBetween(DateTime from, DateTime to) {
    var n = 0;
    for (
      var d = _date(from);
      !d.isAfter(to);
      d = d.add(const Duration(days: 1))
    ) {
      n += day(d)?.learned ?? 0;
    }
    return n;
  }

  /// Note les versets [indexes] comme nouvellement mémorisés aujourd'hui.
  Future<void> markLearned(Riwaya r, Iterable<int> indexes) async {
    final t = today;
    final d = _days.putIfAbsent(dayKey(t), HifzDay.new);
    final fresh = <int>[];
    for (final i in indexes) {
      final card = _cards[r]![i];
      if (card == null) {
        _cards[r]![i] = _newCard(t);
      } else if (card.recited && card.learned == t) {
        // Récité puis coché le même jour : il compte une seule fois.
        card.recited = false;
      } else {
        continue;
      }
      fresh.add(i);
    }
    d.learned += fresh.length;
    await _db.transaction((txn) async {
      for (final i in fresh) {
        await _cardStore.record(_key(r, i)).put(txn, _cards[r]![i]!.toMap());
      }
      await _dayStore.record(dayKey(t)).put(txn, d.toMap());
    });
    notifyListeners();
  }

  static HifzCard _newCard(DateTime t, {bool recited = false}) => HifzCard(
    box: 1,
    due: DateTime(t.year, t.month, t.day + hifzIntervals.first),
    learned: t,
    recited: recited,
  );

  /// Fait entrer en révision, dès demain, les versets [indexes] récités de
  /// mémoire et rend ceux qui n'y étaient pas. Seuls ceux de la portion du
  /// jour comptent comme nouveaux versets mémorisés : les autres étaient
  /// sans doute déjà sus.
  Future<List<int>> addRecited(
    Riwaya r,
    QuranText text,
    Iterable<int> indexes,
  ) async {
    final added = indexes.where((i) => !_cards[r]!.containsKey(i)).toList();
    if (added.isEmpty) return added;
    final sabaq = isSetUp(r) ? plan(r, text).sabaq.toSet() : const <int>{};
    final t = today;
    for (final i in added) {
      _cards[r]![i] = _newCard(t, recited: true);
    }
    final learned = added.where(sabaq.contains).toList();
    await _db.transaction((txn) async {
      for (final i in added) {
        await _cardStore.record(_key(r, i)).put(txn, _cards[r]![i]!.toMap());
      }
    });
    if (learned.isEmpty) {
      notifyListeners();
    } else {
      await markLearned(r, learned);
    }
    return added;
  }

  /// Annule [addRecited] pour les versets [added].
  Future<void> removeRecited(Riwaya r, Iterable<int> added) async {
    final d = day(today);
    final counted = added.where((i) {
      final card = _cards[r]![i];
      return card != null && !card.recited && card.learned == today;
    }).length;
    if (d != null && counted > 0) {
      d.learned = (d.learned - counted).clamp(0, d.learned);
      await _dayStore.record(dayKey(today)).put(_db, d.toMap());
    }
    await forget(r, added);
  }

  /// Enregistre la révision d'un passage avec la note [grade].
  ///
  /// [journal] à false quand le tasmi3 en direct a déjà noté lui-même les
  /// versets ratés ([recordMissed]) : la note ne touche pas au journal.
  Future<void> grade(
    Riwaya r,
    QuranText text,
    Iterable<int> indexes,
    HifzGrade grade, {
    bool journal = true,
  }) async {
    final t = today;
    final d = _days.putIfAbsent(dayKey(t), HifzDay.new);
    final list = indexes.toList();
    for (final i in list) {
      final card = _cards[r]![i] ??= HifzCard(box: 1, due: t, learned: t);
      card.box = switch (grade) {
        HifzGrade.good => (card.box + 1).clamp(1, hifzIntervals.length),
        HifzGrade.hesitant => card.box,
        HifzGrade.again => 1,
      };
      final days = grade == HifzGrade.again ? 1 : hifzIntervals[card.box - 1];
      card.due = DateTime(t.year, t.month, t.day + days);
      d.reviewed++;
      d.reviewedPages += _pageShare(text, i);
      if (grade == HifzGrade.good) d.goodPages += _pageShare(text, i);
    }
    await _db.transaction((txn) async {
      for (final i in list) {
        await _cardStore.record(_key(r, i)).put(txn, _cards[r]![i]!.toMap());
      }
      await _dayStore.record(dayKey(t)).put(txn, d.toMap());
    });
    if (!journal) {
      notifyListeners();
    } else if (grade == HifzGrade.again) {
      await addError(r, list.first);
    } else if (grade == HifzGrade.good) {
      await resolveErrors(r, list);
    } else {
      notifyListeners();
    }
  }

  /// Versets [recited] en tasmi3 direct : ceux de [missed] entrent dans le
  /// journal, les autres, bien récités, en sortent.
  Future<void> recordMissed(
    Riwaya r,
    Iterable<int> recited,
    Set<int> missed,
  ) async {
    for (final i in recited.where(missed.contains)) {
      await addError(r, i);
    }
    await resolveErrors(r, recited.where((i) => !missed.contains(i)));
  }

  // ---- Récitations ----

  /// Récitations du dernier jour récité, dans l'ordre, sans celles refaites
  /// en entier depuis.
  List<HifzRecitation> lastRecitations(Riwaya r) {
    final all = _recitations.values.where((x) => x.riwaya == r).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    if (all.isEmpty) return const [];
    final day = _date(all.last.at);
    return [
      for (final (n, x) in all.indexed)
        if (_date(x.at) == day &&
            !all.skip(n + 1).any((y) => y.first <= x.first && y.next >= x.next))
          x,
    ];
  }

  /// Garde la récitation [x], à la place de celle de même identifiant, et
  /// oublie celles des jours précédents de la même riwaya.
  Future<void> saveRecitation(HifzRecitation x) async {
    final day = _date(x.at);
    final old = [
      for (final o in _recitations.values)
        if (o.riwaya == x.riwaya && _date(o.at).isBefore(day)) o.id,
    ];
    old.forEach(_recitations.remove);
    _recitations[x.id] = x;
    await _db.transaction((txn) async {
      for (final id in old) {
        await _recitationStore.record(id).delete(txn);
      }
      await _recitationStore.record(x.id).put(txn, x.toMap());
    });
    notifyListeners();
  }

  /// Suite proposée après la dernière récitation : les versets qui restent
  /// si elle a été interrompue, sinon autant de versets que la dernière
  /// fois, sans dépasser la sourate. Une sourate finie mène à la suivante,
  /// dans l'ordre choisi ; null après la dernière.
  List<int>? continuation(Riwaya r, QuranText text) {
    final day = lastRecitations(r);
    if (day.isEmpty) return null;
    var x = day.last;
    if (!x.finished) return [for (var i = x.next; i <= x.last; i++) i];
    final next = x.next;
    var count = x.last - x.first + 1;
    // Une récitation reprise en route compte en entier.
    for (final o in day.reversed.skip(1)) {
      if (o.finished || o.next != x.first) break;
      count += o.next - o.first;
      x = o;
    }
    final sura = text.allVerses[next - 1].sura;
    var from = next;
    if (next >= text.allVerses.length || text.allVerses[next].sura != sura) {
      final order = suraOrder();
      var k = order.indexOf(sura) + 1;
      // Un juz' ou un hizb récité couvre plusieurs sourates : on ne
      // repropose pas celles qu'il contient.
      while (k < order.length) {
        final start = text.indexOf(order[k], 1);
        if (start < x.first || start >= next) break;
        k++;
      }
      if (k >= order.length) return null;
      from = text.indexOf(order[k], 1);
    }
    return [
      for (var i = from; i < from + count && i < text.allVerses.length; i++)
        if (text.allVerses[i].sura == text.allVerses[from].sura) i,
    ];
  }

  static double _pageShare(QuranText text, int index) {
    final v = text.allVerses[index];
    return 1 / text.versesOnPage(v.page).length;
  }

  // ---- Plan du jour ----

  /// Ordre dans lequel les sourates sont apprises.
  List<int> suraOrder() => order == HifzOrder.forward
      ? [for (var s = 1; s <= 114; s++) s]
      : [for (var s = 114; s >= 1; s--) s];

  /// Prochains versets à apprendre : les [newPerDay] premiers versets non
  /// mémorisés, dans l'ordre choisi, sans changer de sourate en cours.
  List<int> nextNew(Riwaya r, QuranText text, {int? count}) {
    final n = count ?? newPerDay;
    final out = <int>[];
    for (final s in suraOrder()) {
      final sura = text.suras[s - 1];
      final first = text.indexOf(s, sura.verses.first.number);
      for (var k = 0; k < sura.verses.length; k++) {
        final i = first + k;
        if (_cards[r]!.containsKey(i)) {
          if (out.isNotEmpty) return out;
          continue;
        }
        out.add(i);
        if (out.length >= n) return out;
      }
      if (out.isNotEmpty) return out;
    }
    return out;
  }

  /// Plan pour le jour [on] (aujourd'hui par défaut). La nouvelle portion
  /// disparaît une fois les versets du jour appris ; la révision prend les
  /// versets arrivés à échéance, les plus en retard d'abord, dans la limite
  /// de [reviewPages] pages.
  HifzPlan plan(Riwaya r, QuranText text, {DateTime? on}) {
    final day = _date(on ?? today);
    final isToday = day == today;
    final learnedToday = isToday ? (this.day(day)?.learned ?? 0) : 0;
    final sabaq = learnedToday >= newPerDay
        ? <int>[]
        : nextNew(r, text, count: newPerDay - learnedToday);
    final due =
        [
          for (final e in _cards[r]!.entries)
            if (!e.value.due.isAfter(day) &&
                // Un verset appris aujourd'hui ne se révise pas le jour même.
                !(isToday && e.value.learned == today))
              e,
        ]..sort((a, b) {
          final c = a.value.due.compareTo(b.value.due);
          return c != 0 ? c : a.key.compareTo(b.key);
        });
    final reviewedToday = isToday ? (this.day(day)?.reviewedPages ?? 0) : 0;
    var budget = reviewPages - reviewedToday;
    final chosen = <int>[];
    for (final e in due) {
      if (budget <= 1e-9) break;
      chosen.add(e.key);
      budget -= _pageShare(text, e.key);
    }
    final recent = <int>[], old = <int>[];
    for (final i in chosen) {
      final age = day.difference(_cards[r]![i]!.learned).inDays;
      (age < recentDays ? recent : old).add(i);
    }
    return HifzPlan(
      sabaq: sabaq,
      sabqi: passages(text, recent),
      manzil: passages(text, old),
    );
  }

  /// Regroupe des versets en passages de versets consécutifs d'une même
  /// sourate.
  static List<List<int>> passages(QuranText text, Iterable<int> indexes) {
    final sorted = indexes.toSet().toList()..sort();
    final out = <List<int>>[];
    for (final i in sorted) {
      if (out.isNotEmpty &&
          out.last.last == i - 1 &&
          text.allVerses[i].sura == text.allVerses[i - 1].sura) {
        out.last.add(i);
      } else {
        out.add([i]);
      }
    }
    return out;
  }

  // ---- Jours ----

  HifzDay? day(DateTime d) => _days[dayKey(d)];

  /// Tous les jours enregistrés (pour « Mon avancement »).
  Map<DateTime, HifzDay> get history => {
    for (final e in _days.entries) DateTime.parse(e.key): e.value,
  };

  HifzActivity activityOn(DateTime d) => day(d)?.activity ?? HifzActivity.none;

  /// Jours de hifz (apprentissage ou révision) à la suite jusqu'à
  /// aujourd'hui. Aujourd'hui ne casse pas la série tant qu'il n'est pas
  /// terminé.
  int get streak {
    var n = 0;
    var d = today;
    if (activityOn(d) == HifzActivity.none) {
      d = d.subtract(const Duration(days: 1));
    }
    while (activityOn(d) != HifzActivity.none) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  // ---- Quiz et erreurs ----

  Future<void> recordQuiz(Riwaya r, int index, {required bool correct}) async {
    final t = today;
    final d = _days.putIfAbsent(dayKey(t), HifzDay.new);
    d.quiz++;
    if (correct) d.quizOk++;
    await _dayStore.record(dayKey(t)).put(_db, d.toMap());
    await _saveQuizDay(r, asked: {...quizAskedToday(r), index});
    if (correct) {
      await resolveErrors(r, [index]);
    } else {
      await addError(r, index);
    }
  }

  /// Suivi des quiz du jour ; vide si la dernière note date d'un autre jour.
  Map<String, Object?> _quizDay(Riwaya r) {
    final m = _state['quizDay_${r.name}'] as Map?;
    return m == null || m['day'] != dayKey(today)
        ? const {}
        : m.cast<String, Object?>();
  }

  /// Versets déjà demandés aujourd'hui : un nouveau quiz en prend d'autres.
  Set<int> quizAskedToday(Riwaya r) =>
      ((_quizDay(r)['asked'] as List?) ?? const []).cast<int>().toSet();

  /// Un quiz a été terminé aujourd'hui.
  bool quizDoneToday(Riwaya r) => _quizDay(r)['done'] == true;

  Future<void> markQuizDone(Riwaya r) => _saveQuizDay(r, done: true);

  Future<void> _saveQuizDay(Riwaya r, {Set<int>? asked, bool? done}) async {
    _state['quizDay_${r.name}'] = <String, Object?>{
      'day': dayKey(today),
      'asked': (asked ?? quizAskedToday(r)).toList(),
      'done': done ?? quizDoneToday(r),
    };
    await _saveState();
  }

  List<HifzError> errors(Riwaya r) =>
      _errors[r]!.values.toList()..sort((a, b) => b.last.compareTo(a.last));

  /// Erreurs des jours passés, encore à corriger : celles d'aujourd'hui
  /// attendent le lendemain.
  List<HifzError> errorsToReview(Riwaya r) => [
    for (final e in errors(r))
      if (_date(e.last).isBefore(today)) e,
  ];

  bool hasError(Riwaya r, int index) => _errors[r]!.containsKey(index);

  Future<void> addError(Riwaya r, int index) async {
    final old = _errors[r]![index];
    final e = HifzError(
      index: index,
      count: (old?.count ?? 0) + 1,
      last: _clock(),
    );
    _errors[r]![index] = e;
    await _errorStore.record(_key(r, index)).put(_db, {
      'count': e.count,
      'last': e.last.toIso8601String(),
    });
    notifyListeners();
  }

  Future<void> resolveErrors(Riwaya r, Iterable<int> indexes) async {
    final gone = indexes.where((i) => _errors[r]!.remove(i) != null).toList();
    if (gone.isNotEmpty) {
      await _db.transaction((txn) async {
        for (final i in gone) {
          await _errorStore.record(_key(r, i)).delete(txn);
        }
      });
    }
    notifyListeners();
  }

  Future<void> _saveState() async {
    await _stateStore.record(_stateKey).put(_db, _state);
    notifyListeners();
  }
}

late HifzStore hifzStore;
