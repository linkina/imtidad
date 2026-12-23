import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../firebase/firebase_boot.dart';
import 'firestore_group_backend.dart';
import 'group_backend.dart';
import 'group_models.dart';

/// Part en attente, gardée sur le téléphone pour les rappels (qui sont
/// programmés sans réseau).
typedef PendingPart = ({String group, PendingItem item});

/// Où en est un quiz commencé : prochaine question, points et bonnes
/// réponses déjà acquis, temps restant sur cette question.
typedef QuizProgress = ({int index, int score, int correct, Duration left});

/// Réglages locaux des groupes et lien avec le serveur.
///
/// Rien n'est envoyé tant que l'utilisatrice ne crée ou ne rejoint pas un
/// cercle : le serveur n'est même pas contacté avant l'ouverture de l'écran
/// Groupes.
class GroupsStore extends ChangeNotifier {
  GroupsStore._(this._db, this._state);

  final Database _db;
  final Map<String, Object?> _state;

  static final _store = stringMapStoreFactory.store('groups_state');
  static const _key = 'state';

  static Future<GroupsStore> open(Database db) async => GroupsStore._(
    db,
    Map<String, Object?>.of(await _store.record(_key).get(db) ?? const {}),
  );

  Future<void> _save() async {
    notifyListeners();
    await _store.record(_key).put(_db, _state);
  }

  // ---- Réglages ----

  /// Nom affiché dans les cercles (proposé en créant ou rejoignant).
  String? get myName => _state['name'] as String?;
  Future<void> setMyName(String name) {
    _state['name'] = name;
    return _save();
  }

  bool get remind => (_state['remind'] as bool?) ?? true;
  Future<void> setRemind(bool v) {
    _state['remind'] = v;
    return _save();
  }

  /// Heure du rappel « ta part de la khatma » (minutes depuis minuit).
  int get remindMinutes => (_state['remindMinutes'] as int?) ?? 20 * 60;
  Future<void> setRemindMinutes(int v) {
    _state['remindMinutes'] = v;
    return _save();
  }

  /// A déjà ouvert un cercle : on peut se connecter au démarrage.
  bool get joinedOnce => (_state['joinedOnce'] as bool?) ?? false;

  // ---- Parts en attente (pour les rappels et l'Accueil) ----

  List<PendingPart> get pending => [
    for (final e in (_state['pending'] as List?) ?? const [])
      if (e is Map)
        if (PendingItem.fromMap(e) case final item?)
          (group: '${e['group']}', item: item),
  ];

  /// Met à jour les parts en attente du cercle [g].
  Future<void> updatePending(Group g, List<PendingItem> mine) {
    final others = [
      for (final e in (_state['pending'] as List?) ?? const [])
        if (e is Map && e['gid'] != g.id) e,
    ];
    final next = [
      ...others,
      for (final p in mine) {'gid': g.id, 'group': g.name, ...p.toMap()},
    ];
    if (listEquals(
      [for (final e in next) e.toString()],
      [for (final e in (_state['pending'] as List?) ?? const []) e.toString()],
    )) {
      return Future.value();
    }
    _state['pending'] = next;
    return _save();
  }

  /// Nombre de cercles dont je suis membre (vu à la dernière ouverture de
  /// la liste), pour le récap du dimanche.
  int get circleCount => (_state['circles'] as num?)?.toInt() ?? 0;

  /// Oublie les cercles quittés.
  Future<void> keepPendingFor(Iterable<String> groupIds) {
    final ids = groupIds.toSet();
    final list = (_state['pending'] as List?) ?? const [];
    final kept = [
      for (final e in list)
        if (e is Map && ids.contains(e['gid'])) e,
    ];
    if (kept.length == list.length && circleCount == ids.length) {
      return Future.value();
    }
    _state['pending'] = kept;
    _state['circles'] = ids.length;
    return _save();
  }

  // ---- Quiz commencé, à reprendre ----

  static const _maxQuizProgress = 20;

  Map<String, Object?> get _quizProgress => {
    ...?(_state['quizProgress'] as Map?)?.cast<String, Object?>(),
  };

  /// Avancement du quiz [key], gardé sur le téléphone seulement.
  QuizProgress? quizProgress(String key) {
    final m = _quizProgress[key];
    if (m is! Map) return null;
    int read(String k) => (m[k] as num?)?.toInt() ?? 0;
    return (
      index: read('index'),
      score: read('score'),
      correct: read('correct'),
      left: Duration(milliseconds: read('left')),
    );
  }

  /// Enregistre l'avancement, ou l'efface ([p] null). Sans prévenir les
  /// écrans : aucun ne l'affiche, et l'appel peut venir d'un écran qui se
  /// ferme.
  Future<void> setQuizProgress(String key, QuizProgress? p) async {
    final all = _quizProgress..remove(key);
    if (p != null) {
      all[key] = {
        'index': p.index,
        'score': p.score,
        'correct': p.correct,
        'left': p.left.inMilliseconds,
      };
    }
    // Les plus anciens (quiz jamais finis) sont oubliés.
    while (all.length > _maxQuizProgress) {
      all.remove(all.keys.first);
    }
    _state['quizProgress'] = all;
    await _store.record(_key).put(_db, _state);
  }

  // ---- Serveur ----

  GroupBackend? _backend;

  /// Serveur imposé (tests, aperçu).
  set backend(GroupBackend? b) => _backend = b;

  /// Connexion au serveur ; null hors ligne ou sur le web.
  Future<GroupBackend?> connect() async {
    if (_backend case final b?) return b;
    if (!await FirebaseBoot.ensure()) return null;
    return _backend = FirestoreGroupBackend();
  }

  GroupBackend? get backendIfConnected => _backend;

  Future<void> markJoined() {
    if (joinedOnce) return Future.value();
    _state['joinedOnce'] = true;
    return _save();
  }
}

late GroupsStore groupsStore;
