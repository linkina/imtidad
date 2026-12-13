import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import 'adhkar_data.dart';

/// Avant cette heure, on est encore dans la soirée de la veille.
const adhkarDayStartHour = 4;

/// Jour des adhkar pour l'instant [now].
DateTime adhkarDay(DateTime now) {
  final d = now.hour < adhkarDayStartHour
      ? now.subtract(const Duration(days: 1))
      : now;
  return DateTime(d.year, d.month, d.day);
}

/// Moment proposé : le matin jusqu'à l'Asr ([asr], sinon 15 h), puis le
/// soir jusqu'à la fin de la nuit.
AdhkarMoment momentAt(DateTime now, {DateTime? asr}) {
  if (now.hour < adhkarDayStartHour) return AdhkarMoment.evening;
  final limit = asr ?? DateTime(now.year, now.month, now.day, 15);
  return now.isBefore(limit) ? AdhkarMoment.morning : AdhkarMoment.evening;
}

/// Résultat d'un appui sur le tasbih, pour la vibration.
enum TasbihTap { normal, mark33, goal }

/// Où l'utilisateur range un dhikr de « Mes adkar ».
enum MyDhikrPlace { free, morning, evening, sleep, waking }

/// Un dhikr de la liste personnelle du tasbih : pris dans la base vérifiée
/// ([dhikrKey]) ou ajouté par l'utilisateur ([label], qu'il a écrit). Ceux
/// que l'utilisateur a ajoutés forment aussi « Mes adkar ».
class TasbihItem {
  TasbihItem({
    required this.id,
    this.dhikrKey,
    this.label,
    required this.goal,
    this.fadl,
    this.place = MyDhikrPlace.free,
  });

  TasbihItem.fromMap(Map<String, Object?> m)
    : id = m['id']! as String,
      dhikrKey = m['key'] as String?,
      label = m['label'] as String?,
      goal = (m['goal'] as int?) ?? 0,
      fadl = m['fadl'] as String?,
      place =
          MyDhikrPlace.values.where((p) => p.name == m['place']).firstOrNull ??
          MyDhikrPlace.free;

  final String id;
  final String? dhikrKey;
  final String? label;

  /// Avantages ou récompense, écrits librement par l'utilisateur.
  final String? fadl;

  /// Où il apparaît : seulement dans « Mes adkar », ou aussi à la fin
  /// d'une séance.
  final MyDhikrPlace place;

  /// Répétitions visées dans « Mes adkar » (au moins une).
  int get times => goal < 1 ? 1 : goal;

  /// Séance du matin ou du soir où il est ajouté, sinon null.
  AdhkarMoment? get moment => switch (place) {
    MyDhikrPlace.morning => AdhkarMoment.morning,
    MyDhikrPlace.evening => AdhkarMoment.evening,
    _ => null,
  };

  /// Le même dhikr, tel qu'il apparaît dans une séance.
  Dhikr asDhikr(AdhkarMoment m) => Dhikr.mine(
    id: id,
    text: label ?? '',
    count: times,
    moment: m,
    fadl: fadl ?? '',
  );

  /// Objectif (0 : sans objectif).
  final int goal;

  bool get addedByMe => dhikrKey == null;

  Map<String, Object?> toMap() => {
    'id': id,
    if (dhikrKey != null) 'key': dhikrKey,
    if (label != null) 'label': label,
    'goal': goal,
    if (fadl != null && fadl!.isNotEmpty) 'fadl': fadl,
    if (place != MyDhikrPlace.free) 'place': place.name,
  };
}

/// Séances faites, avancement du jour, favoris, tasbih et réglages.
class AdhkarStore extends ChangeNotifier {
  AdhkarStore._(this._db, this._state, this._days, this._clock);

  final Database _db;
  final Map<String, Object?> _state;

  /// Jour (aaaa-mm-jj) → moments terminés.
  final Map<String, Set<AdhkarMoment>> _days;
  final DateTime Function() _clock;

  static final _stateStore = stringMapStoreFactory.store('adhkar_state');
  static final _dayStore = stringMapStoreFactory.store('adhkar_days');
  static const _stateKey = 'state';

  static Future<AdhkarStore> open(
    Database db, {
    DateTime Function()? clock,
  }) async {
    final state = Map<String, Object?>.of(
      await _stateStore.record(_stateKey).get(db) ?? const {},
    );
    final days = <String, Set<AdhkarMoment>>{
      for (final r in await _dayStore.find(db))
        r.key: {
          for (final m in AdhkarMoment.values)
            if (r.value[m.name] == true) m,
        },
    };
    final store = AdhkarStore._(db, state, days, clock ?? DateTime.now);
    // Les adkar de l'utilisateur rangés au matin ou au soir finissent la
    // séance correspondante.
    AdhkarData.mineFor = store.mineFor;
    return store;
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  DateTime get today => adhkarDay(_clock());

  // ---- Séances ----

  bool done(DateTime day, AdhkarMoment m) =>
      _days[dayKey(day)]?.contains(m) ?? false;

  /// Jours avec au moins une séance terminée (pour « Mon avancement »).
  Map<DateTime, Set<AdhkarMoment>> get history => {
    for (final e in _days.entries)
      if (e.value.isNotEmpty) DateTime.parse(e.key): Set.of(e.value),
  };

  String _progressKey(AdhkarMoment m) => '${dayKey(today)}:${m.name}';

  /// Répétitions déjà faites aujourd'hui pour [d] pendant la séance [m].
  int countOf(AdhkarMoment m, Dhikr d) => _countKey(m, d.key);

  int _countKey(AdhkarMoment m, String key) {
    final p = _state['progress'];
    if (p is! Map) return 0;
    final s = p[_progressKey(m)];
    return s is Map ? (s[key] as int? ?? 0) : 0;
  }

  /// Une répétition de plus. Renvoie true quand [d] vient d'être terminé.
  /// Quand tous les adhkar de [all] sont faits, la séance est notée.
  Future<bool> increment(AdhkarMoment m, Dhikr d, List<Dhikr> all) async {
    final n = countOf(m, d);
    if (n >= d.count) return false;
    _bump(m, d.key, n + 1);
    final finished = n + 1 >= d.count;
    if (finished && all.every((x) => x == d || countOf(m, x) >= x.count)) {
      await _markDone(today, m);
    }
    await _saveState();
    return finished;
  }

  /// Écrit l'avancement [value] de [dhikrKey] pour la séance [m].
  void _bump(AdhkarMoment m, String dhikrKey, int value) {
    final key = _progressKey(m);
    final old = _state['progress'];
    // On ne garde que l'avancement d'aujourd'hui.
    final progress = <String, Object?>{
      if (old is Map)
        for (final e in old.entries)
          if ((e.key as String).startsWith(dayKey(today)))
            e.key as String: e.value,
    };
    final session = Map<String, Object?>.of(
      (progress[key] as Map?)?.cast<String, Object?>() ?? const {},
    );
    session[dhikrKey] = value;
    progress[key] = session;
    _state['progress'] = progress;
  }

  /// Adhkar terminés de la séance [m] aujourd'hui.
  int doneCount(AdhkarMoment m, List<Dhikr> all) =>
      all.where((d) => countOf(m, d) >= d.count).length;

  Future<void> _markDone(DateTime day, AdhkarMoment m) async {
    final key = dayKey(day);
    final set = _days.putIfAbsent(key, () => {})..add(m);
    await _dayStore.record(key).put(_db, {
      for (final x in AdhkarMoment.values) x.name: set.contains(x),
    });
  }

  /// Jours de suite avec au moins une séance. Aujourd'hui ne casse pas la
  /// série tant qu'il n'est pas fini.
  int get streak => _streak((s) => s.isNotEmpty);

  /// Jours de suite avec le matin ET le soir.
  int get fullStreak => _streak((s) => s.length == AdhkarMoment.values.length);

  int _streak(bool Function(Set<AdhkarMoment>) ok) {
    var n = 0;
    final start = today;
    var d = start;
    for (var i = 0; i < 3660; i++) {
      if (ok(_days[dayKey(d)] ?? const {})) {
        n++;
      } else if (d != start) {
        break;
      }
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  bool get started => _days.values.any((s) => s.isNotEmpty);

  // ---- Favoris ----

  List<String> get favorites =>
      ((_state['favorites'] as List?) ?? const []).cast<String>();

  bool isFavorite(Dhikr d) => favorites.contains(d.key);

  Future<void> toggleFavorite(Dhikr d) async {
    final f = favorites.toList();
    f.contains(d.key) ? f.remove(d.key) : f.add(d.key);
    _state['favorites'] = f;
    await _saveState();
  }

  // ---- Affichage ----

  bool get showTranslit => _state['translit'] != false;
  bool get showTranslation => _state['translation'] != false;
  double get textScale => (_state['scale'] as num?)?.toDouble() ?? 1.0;

  Future<void> setDisplay({
    bool? translit,
    bool? translation,
    double? scale,
  }) async {
    if (translit != null) _state['translit'] = translit;
    if (translation != null) _state['translation'] = translation;
    if (scale != null) _state['scale'] = scale;
    await _saveState();
  }

  // ---- Tasbih libre ----

  int get tasbihCount => (_state['tasbih'] as int?) ?? 0;
  int get tasbihTotal => (_state['tasbih_total'] as int?) ?? 0;

  /// Objectif du tasbih (0 : sans objectif).
  int get tasbihGoal => (_state['tasbih_goal'] as int?) ?? 33;

  /// Tours terminés depuis la dernière remise à zéro.
  int get tasbihRounds => (_state['tasbih_rounds'] as int?) ?? 0;

  /// Vibration à chaque appui et à l'objectif.
  bool get tasbihVibrate => _state['tasbih_vibrate'] != false;

  /// Demander confirmation avant de remettre à zéro.
  bool get tasbihConfirmReset => _state['tasbih_confirm'] != false;

  Map<String, int> get _tasbihDays => {
    for (final e in ((_state['tasbih_days'] as Map?) ?? const {}).entries)
      e.key as String: e.value as int,
  };

  /// Tasbih du jour [day] (jour des adhkar, qui commence à 4 h).
  int tasbihOn(DateTime day) => _tasbihDays[dayKey(day)] ?? 0;

  /// Tasbih par jour, du plus récent au plus ancien.
  List<(DateTime, int)> get tasbihHistory {
    final list = [
      for (final e in _tasbihDays.entries)
        if (e.value > 0) (DateTime.parse(e.key), e.value),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return list;
  }

  void _addToday(int n) {
    final days = _tasbihDays;
    final key = dayKey(today);
    final v = (days[key] ?? 0) + n;
    if (v <= 0) {
      days.remove(key);
    } else {
      days[key] = v;
    }
    // Un peu plus d'un an d'historique suffit.
    final oldest = dayKey(today.subtract(const Duration(days: 400)));
    days.removeWhere((k, _) => k.compareTo(oldest) < 0);
    _state['tasbih_days'] = days;
  }

  /// Un dhikr. Une fois l'objectif atteint, l'appui suivant commence un
  /// nouveau tour. Dit si cet appui atteint l'objectif, ou un multiple de
  /// 33 quand ce rappel est activé.
  Future<TasbihTap> tasbihTap() async {
    final goal = tasbihGoal;
    var count = tasbihCount;
    if (goal > 0 && count >= goal) count = 0;
    count++;
    final reached = goal > 0 && count == goal;
    _state['tasbih'] = count;
    if (reached) _state['tasbih_rounds'] = tasbihRounds + 1;
    _state['tasbih_total'] = tasbihTotal + 1;
    _addToday(1);
    await _saveState();
    if (reached) return TasbihTap.goal;
    if (tasbihEvery33 && count % 33 == 0) return TasbihTap.mark33;
    return TasbihTap.normal;
  }

  /// Vibration plus forte tous les 33.
  bool get tasbihEvery33 => _state['tasbih_every33'] == true;

  // ---- Liste personnelle du tasbih ----

  List<TasbihItem> get tasbihItems => [
    for (final m in (_state['tasbih_items'] as List?) ?? const [])
      TasbihItem.fromMap(Map<String, Object?>.from(m as Map)),
  ];

  /// Dhikr choisi pour le tasbih, ou null pour le tasbih libre.
  TasbihItem? get tasbihItem {
    final id = _state['tasbih_item'];
    return tasbihItems.where((i) => i.id == id).firstOrNull;
  }

  /// Ajoute un dhikr à la liste et le choisit pour le tasbih ([select]).
  Future<TasbihItem> addTasbihItem({
    String? dhikrKey,
    String? label,
    required int goal,
    String? fadl,
    MyDhikrPlace place = MyDhikrPlace.free,
    bool select = true,
  }) async {
    // Identifiant unique, même pour deux ajouts dans la même seconde.
    final next = (_state['tasbih_next_id'] as int?) ?? 1;
    _state['tasbih_next_id'] = next + 1;
    final item = TasbihItem(
      id: '$next',
      dhikrKey: dhikrKey,
      label: label?.trim(),
      goal: goal < 0 ? 0 : goal,
      fadl: fadl?.trim(),
      place: place,
    );
    _state['tasbih_items'] = [
      for (final i in tasbihItems) i.toMap(),
      item.toMap(),
    ];
    if (select) {
      await selectTasbihItem(item);
    } else {
      await _saveState();
    }
    return item;
  }

  /// Modifie un dhikr ajouté par l'utilisateur (texte, nombre, bienfaits).
  Future<void> updateTasbihItem(
    String id, {
    required String label,
    required int goal,
    String? fadl,
    MyDhikrPlace? place,
  }) async {
    _state['tasbih_items'] = [
      for (final i in tasbihItems)
        if (i.id == id)
          TasbihItem(
            id: i.id,
            dhikrKey: i.dhikrKey,
            label: label.trim(),
            goal: goal < 0 ? 0 : goal,
            fadl: fadl?.trim(),
            place: place ?? i.place,
          ).toMap()
        else
          i.toMap(),
    ];
    // Le compteur du tasbih suit le nouvel objectif.
    if (_state['tasbih_item'] == id) {
      await setTasbihGoal(goal);
    } else {
      await _saveState();
    }
  }

  // ---- Mes adkar ----

  /// Adkar écrits par l'utilisateur (les mêmes que dans le tasbih).
  List<TasbihItem> get myAdhkar => [
    for (final i in tasbihItems)
      if (i.addedByMe) i,
  ];

  Map<String, Object?> get _myToday {
    final p = _state['my_progress'];
    if (p is! Map) return const {};
    final d = p[dayKey(today)];
    return d is Map ? d.cast<String, Object?>() : const {};
  }

  /// Adkar de l'utilisateur rangés à [place].
  List<TasbihItem> myAdhkarAt(MyDhikrPlace place) => [
    for (final i in myAdhkar)
      if (i.place == place) i,
  ];

  /// Adkar de l'utilisateur à ajouter à la fin de la séance [m].
  List<Dhikr> mineFor(AdhkarMoment m) => [
    for (final i in myAdhkar)
      if (i.moment == m) i.asDhikr(m),
  ];

  /// Répétitions faites aujourd'hui pour [item] (le même compteur que dans
  /// la séance du matin ou du soir quand il y est rangé).
  int myCount(TasbihItem item) {
    final m = item.moment;
    if (m != null) return _countKey(m, item.asDhikr(m).key);
    return (_myToday[item.id] as int?) ?? 0;
  }

  /// Une répétition de plus. Renvoie true quand [item] vient d'être terminé.
  Future<bool> myIncrement(TasbihItem item) async {
    final n = myCount(item);
    if (n >= item.times) return false;
    final m = item.moment;
    if (m != null) {
      _bump(m, item.asDhikr(m).key, n + 1);
    } else {
      // On ne garde que l'avancement d'aujourd'hui.
      _state['my_progress'] = {
        dayKey(today): {..._myToday, item.id: n + 1},
      };
      _addMyDay();
    }
    await _saveState();
    return n + 1 >= item.times;
  }

  /// Jours avec au moins une répétition d'un de « Mes adkar » sans moment
  /// (pour le défi de Dhul-Hijja).
  Set<String> get _myDays => {
    for (final k in (_state['my_days'] as List?) ?? const []) k as String,
  };

  bool myFreeOn(DateTime day) => _myDays.contains(dayKey(day));

  void _addMyDay() {
    final oldest = dayKey(today.subtract(const Duration(days: 400)));
    _state['my_days'] = [
      for (final k in {..._myDays, dayKey(today)})
        if (k.compareTo(oldest) >= 0) k,
    ]..sort();
  }

  /// Adkar de « Mes adkar » terminés aujourd'hui.
  int myDoneCount() => myAdhkar.where((i) => myCount(i) >= i.times).length;

  Future<void> removeTasbihItem(String id) async {
    _state['tasbih_items'] = [
      for (final i in tasbihItems)
        if (i.id != id) i.toMap(),
    ];
    if (_state['tasbih_item'] == id) _state.remove('tasbih_item');
    await _saveState();
  }

  /// Choisit [item] (null : tasbih libre). Son objectif devient celui du
  /// compteur, qui repart de zéro.
  Future<void> selectTasbihItem(TasbihItem? item) async {
    if (item == null) {
      _state.remove('tasbih_item');
      _state['tasbih'] = 0;
      _state['tasbih_rounds'] = 0;
      await _saveState();
      return;
    }
    _state['tasbih_item'] = item.id;
    await setTasbihGoal(item.goal);
  }

  /// Annule le dernier appui (-1).
  Future<void> tasbihUndo() async {
    final count = tasbihCount;
    if (count <= 0) return;
    final goal = tasbihGoal;
    if (goal > 0 && count == goal && tasbihRounds > 0) {
      _state['tasbih_rounds'] = tasbihRounds - 1;
    }
    _state['tasbih'] = count - 1;
    if (tasbihTotal > 0) _state['tasbih_total'] = tasbihTotal - 1;
    _addToday(-1);
    await _saveState();
  }

  /// Remet le compteur et les tours à zéro (le total et l'historique
  /// restent).
  Future<void> tasbihReset() async {
    _state['tasbih'] = 0;
    _state['tasbih_rounds'] = 0;
    await _saveState();
  }

  Future<void> setTasbihGoal(int goal) async {
    _state['tasbih_goal'] = goal < 0 ? 0 : goal;
    _state['tasbih'] = 0;
    _state['tasbih_rounds'] = 0;
    await _saveState();
  }

  Future<void> setTasbihOptions({
    bool? vibrate,
    bool? confirmReset,
    bool? every33,
  }) async {
    if (vibrate != null) _state['tasbih_vibrate'] = vibrate;
    if (every33 != null) _state['tasbih_every33'] = every33;
    if (confirmReset != null) _state['tasbih_confirm'] = confirmReset;
    await _saveState();
  }

  // ---- Rappels ----

  bool get remindMorning => _state['remind_morning'] == true;
  bool get remindEvening => _state['remind_evening'] == true;

  Future<void> setReminders({bool? morning, bool? evening}) async {
    if (morning != null) _state['remind_morning'] = morning;
    if (evening != null) _state['remind_evening'] = evening;
    await _saveState();
  }

  Future<void> _saveState() async {
    await _stateStore.record(_stateKey).put(_db, _state);
    notifyListeners();
  }
}

late AdhkarStore adhkarStore;
