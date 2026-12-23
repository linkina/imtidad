import 'dart:async';
import 'dart:math';

import 'group_models.dart';
import 'quiz/quiz_models.dart';
import 'quiz/written_question.dart';

/// Erreurs prévues, affichées avec un message clair.
enum GroupError { unknownCode, full, offline }

class GroupException implements Exception {
  const GroupException(this.error);
  final GroupError error;

  @override
  String toString() => 'GroupException($error)';
}

/// Accès aux cercles. En vrai : Firestore ([FirestoreGroupBackend]) ; en
/// test et en aperçu : [MemoryGroupBackend].
abstract class GroupBackend {
  /// Identifiant (anonyme) de l'utilisatrice.
  String get uid;

  Stream<List<Group>> myGroups();
  Stream<Group?> group(String id);
  Stream<List<Member>> members(String id);

  /// Crée un cercle dont la khatma ensemble commence le [startDay].
  Future<Group> create({
    required String name,
    required String riwaya,
    required String memberName,
    required Pace pace,
    required int total,
    required DateTime startDay,
  });

  /// Rejoint le cercle du [code] ; [GroupException] si le code n'existe pas
  /// ou si le cercle est plein ([maxMembers]). Déjà membre : renvoie le
  /// cercle, sans toucher à sa fiche.
  Future<Group> join(String code, String memberName);

  /// Ancien cercle (parts réparties) → khatma ensemble. Réservé à la
  /// créatrice.
  Future<void> convert(Group g, Pace pace, int total, DateTime startDay);

  /// Khatma suivante, à partir du [startDay]. Réservé à la créatrice ; rien
  /// si quelqu'un l'a déjà lancée.
  Future<void> nextKhatma(Group g, DateTime startDay);

  /// Note la portion du jour [day] comme lue (ou non) dans la khatma en
  /// cours.
  Future<void> setRead(Group g, Member me, int day, bool read);

  /// Quitte le cercle. La créatrice confie le cercle au membre suivant ;
  /// seule, elle le supprime.
  Future<void> leave(Group g);

  // Réservé à la créatrice.
  Future<void> removeMember(Group g, String uid);
  Future<void> rename(Group g, String name);
  Future<void> delete(Group g);

  Future<void> setMyName(Group g, String name);

  // ---- Quiz ----

  /// Rythme, niveau et source des questions du quiz. Réservé à la
  /// créatrice.
  Future<void> setQuizSettings(Group g, QuizSettings s);

  /// Commence le quiz [s.period]. Faux s'il était déjà
  /// commencé.
  Future<bool> startQuiz(Group g, QuizScore s);

  /// Note finale du quiz commencé, ou meilleure note d'un quiz rejoué.
  Future<void> finishQuiz(Group g, String period, int score, int correct);

  /// Mon résultat pour la période, ou null si je n'ai pas joué.
  Stream<QuizScore?> myQuizScore(String gid, String period);

  /// Résultats de la semaine ([week]) ou du mois ([month]).
  Stream<List<QuizScore>> quizScores(String gid, {String? week, String? month});

  /// Nombre de quiz joués dans le cercle depuis le début (insignes), compté
  /// par le serveur : télécharger tous les résultats userait le quota gratuit.
  Future<int> quizCount(String gid);

  /// Série de questions figée pour [setId] : celle déjà fixée par un autre
  /// membre, sinon [pick] (qu'on enregistre).
  Future<List<String>> quizSet(
    Group g,
    String setId,
    List<String> Function() pick,
  );

  // ---- Questions écrites dans le cercle (créatrice) ----

  Stream<List<WrittenQuestion>> circleQuestions(String gid);
  Future<List<WrittenQuestion>> loadCircleQuestions(String gid);

  /// Crée (id vide) ou modifie une question du cercle.
  Future<void> saveCircleQuestion(Group g, WrittenQuestion q);
  Future<void> deleteCircleQuestion(Group g, String id);

  // ---- Banque de questions (admin et testeurs) ----

  /// Toutes les questions (testeurs et admin) ou seulement les validées.
  Stream<List<WrittenQuestion>> bankQuestions({required bool all});

  /// Questions validées dans la langue [lang].
  Future<List<WrittenQuestion>> validatedBank(String lang);

  /// Crée (id vide) ou modifie une question ; renvoie son id.
  Future<String> saveBankQuestion(WrittenQuestion q);
  Future<void> deleteBankQuestion(String id);

  /// Question signalée par un joueur : retirée du jeu jusqu'à relecture.
  Future<void> flagBankQuestion(String id);

  // ---- Hifz du cercle et verset de la semaine ----

  /// Sourate à mémoriser ensemble (0 : aucune). Réservé à la créatrice.
  ///
  /// Avec un rythme ([perDay] > 0), programme quotidien des versets [from]
  /// à [to] à partir de [start] ; les jours cochés repartent de zéro.
  Future<void> setCircleHifz(
    Group g,
    int sura, {
    int from = 1,
    int to = 0,
    int perDay = 0,
    DateTime? start,
  });

  /// Je coche ([learned]) ou décoche le jour [day] du programme de hifz.
  Future<void> setHifzDay(Group g, Member me, int day, bool learned);

  /// Je valide la sourate [sura] par le tasmi3.
  Future<void> setHifzDone(Group g, int sura);

  /// Verset de la semaine (sourate 0 : aucun). Réservé à la créatrice.
  Future<void> setWeekVerse(Group g, int sura, int ayah, DateTime day);
}

/// Champs du cercle pour un nouveau hifz (voir
/// [GroupBackend.setCircleHifz]).
Map<String, Object?> circleHifzFields(
  Group g,
  int sura,
  int from,
  int to,
  int perDay,
  DateTime? start,
) {
  final plan = sura > 0 && perDay > 0 && start != null && to >= from;
  return {
    'hifzSura': sura,
    'hifzFrom': plan ? from : 1,
    'hifzTo': plan ? to : 0,
    'hifzPerDay': plan ? perDay : 0,
    'hifzStart': plan ? dayString(start) : null,
    'hifzRound': g.hifzRound + 1,
  };
}

/// Fiche de [me] après avoir coché ([read]) ou décoché le jour [day] de la
/// khatma en cours de [g].
Member withRead(Group g, Member me, int day, bool read) {
  final days = {...me.daysIn(g.round)};
  final changed = read ? days.add(day) : days.remove(day);
  return me.copyWith(
    doneCount: max(0, me.doneCount + (changed ? (read ? 1 : -1) : 0)),
    readRound: g.round,
    readDays: days,
  );
}

/// Cercles en mémoire, pour les tests et l'aperçu web.
class MemoryGroupBackend implements GroupBackend {
  MemoryGroupBackend({this.uid = 'me', Random? random})
    : _random = random ?? Random(1);

  @override
  String uid;
  final Random _random;

  final groups = <String, Group>{};
  final membersOf = <String, Map<String, Member>>{};
  final _changes = StreamController<void>.broadcast(sync: true);
  var _next = 0;

  void _changed() => _changes.add(null);

  Stream<T> _watch<T>(T Function() read) => Stream.multi((c) {
    c.add(read());
    final sub = _changes.stream.listen((_) => c.add(read()));
    c.onCancel = sub.cancel;
  });

  @override
  Stream<List<Group>> myGroups() => _watch(
    () => groups.values.where((g) => g.memberUids.contains(uid)).toList(),
  );

  @override
  Stream<Group?> group(String id) => _watch(() {
    final g = groups[id];
    return g != null && g.memberUids.contains(uid) ? g : null;
  });

  @override
  Stream<List<Member>> members(String id) =>
      _watch(() => (membersOf[id] ?? const {}).values.toList());

  @override
  Future<Group> create({
    required String name,
    required String riwaya,
    required String memberName,
    required Pace pace,
    required int total,
    required DateTime startDay,
  }) async {
    String code;
    do {
      code = newGroupCode(_random);
    } while (groups.values.any((g) => g.code == code));
    final g = Group(
      id: 'g${_next++}',
      name: name,
      code: code,
      ownerUid: uid,
      riwaya: riwaya,
      round: 1,
      memberUids: [uid],
      pace: pace,
      total: total,
      startDay: startDay,
    );
    groups[g.id] = g;
    membersOf[g.id] = {uid: Member(uid: uid, name: memberName)};
    _changed();
    return g;
  }

  @override
  Future<Group> join(String code, String memberName) async {
    final g = groups.values.where((g) => g.code == code).firstOrNull;
    if (g == null) throw const GroupException(GroupError.unknownCode);
    if (g.memberUids.contains(uid)) return g;
    if (g.memberUids.length >= maxMembers) {
      throw const GroupException(GroupError.full);
    }
    final j = g.copyWith(memberUids: [...g.memberUids, uid]);
    groups[g.id] = j;
    membersOf[g.id]![uid] = Member(uid: uid, name: memberName);
    _changed();
    return j;
  }

  @override
  Future<void> convert(Group g, Pace pace, int total, DateTime startDay) async {
    final cur = groups[g.id]!;
    if (!cur.legacy) return;
    groups[g.id] = cur.copyWith(
      kind: Group.togetherKind,
      pace: pace,
      total: total,
      startDay: startDay,
    );
    _changed();
  }

  @override
  Future<void> nextKhatma(Group g, DateTime startDay) async {
    final cur = groups[g.id]!;
    if (cur.round != g.round) return;
    groups[g.id] = cur.copyWith(round: cur.round + 1, startDay: startDay);
    _changed();
  }

  @override
  Future<void> setRead(Group g, Member me, int day, bool read) async {
    final cur = membersOf[g.id]![uid] ?? me;
    membersOf[g.id]![uid] = withRead(g, cur, day, read);
    _changed();
  }

  @override
  Future<void> leave(Group g) async {
    final cur = groups[g.id]!;
    final others = cur.memberUids.where((u) => u != uid).toList();
    if (others.isEmpty) return delete(g);
    if (cur.isOwner(uid)) {
      groups[g.id] = cur.copyWith(ownerUid: others.first);
    }
    await _remove(g, uid);
  }

  @override
  Future<void> removeMember(Group g, String uid) => _remove(g, uid);

  Future<void> _remove(Group g, String who) async {
    final cur = groups[g.id]!;
    groups[g.id] = cur.copyWith(
      memberUids: cur.memberUids.where((u) => u != who).toList(),
    );
    membersOf[g.id]!.remove(who);
    _changed();
  }

  @override
  Future<void> rename(Group g, String name) async {
    groups[g.id] = groups[g.id]!.copyWith(name: name);
    _changed();
  }

  @override
  Future<void> delete(Group g) async {
    groups.remove(g.id);
    membersOf.remove(g.id);
    _changed();
  }

  /// gid → docId → résultat.
  final quizOf = <String, Map<String, QuizScore>>{};

  @override
  Future<void> setQuizSettings(Group g, QuizSettings s) async {
    groups[g.id] = groups[g.id]!.copyWith(
      quizRhythm: s.rhythm.name,
      quizLevel: s.level.name,
      quizSource: s.source.name,
      quizTheme: s.theme,
      quizLang: s.lang,
    );
    _changed();
  }

  /// gid → setId → questions figées.
  final quizSets = <String, Map<String, List<String>>>{};

  @override
  Future<List<String>> quizSet(
    Group g,
    String setId,
    List<String> Function() pick,
  ) async => quizSets.putIfAbsent(g.id, () => {}).putIfAbsent(setId, pick);

  /// gid → id → question.
  final circleQuestionsOf = <String, Map<String, WrittenQuestion>>{};

  List<WrittenQuestion> _circle(String gid) =>
      (circleQuestionsOf[gid] ?? const {}).values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));

  @override
  Stream<List<WrittenQuestion>> circleQuestions(String gid) =>
      _watch(() => _circle(gid));

  @override
  Future<List<WrittenQuestion>> loadCircleQuestions(String gid) async =>
      _circle(gid);

  @override
  Future<void> saveCircleQuestion(Group g, WrittenQuestion q) async {
    final id = q.id.isEmpty ? 'q${_next++}' : q.id;
    circleQuestionsOf.putIfAbsent(g.id, () => {})[id] = q.copyWith(id: id);
    _changed();
  }

  @override
  Future<void> deleteCircleQuestion(Group g, String id) async {
    circleQuestionsOf[g.id]?.remove(id);
    _changed();
  }

  /// id → question de la banque.
  final bank = <String, WrittenQuestion>{};

  List<WrittenQuestion> _bank(bool all) => [
    for (final q in bank.values)
      if (all || q.validated) q,
  ]..sort((a, b) => a.id.compareTo(b.id));

  @override
  Stream<List<WrittenQuestion>> bankQuestions({required bool all}) =>
      _watch(() => _bank(all));

  @override
  Future<List<WrittenQuestion>> validatedBank(String lang) async => [
    for (final q in _bank(false))
      if (q.lang == lang) q,
  ];

  @override
  Future<String> saveBankQuestion(WrittenQuestion q) async {
    final id = q.id.isEmpty ? 'b${_next++}' : q.id;
    bank[id] = q.copyWith(id: id, reported: false);
    _changed();
    return id;
  }

  @override
  Future<void> deleteBankQuestion(String id) async {
    bank.remove(id);
    _changed();
  }

  @override
  Future<void> flagBankQuestion(String id) async {
    if (bank[id] case final q?) bank[id] = q.copyWith(reported: true);
    _changed();
  }

  @override
  Future<bool> startQuiz(Group g, QuizScore s) async {
    final q = quizOf.putIfAbsent(g.id, () => {});
    final id = QuizScore.docId(s.period, uid);
    if (q.containsKey(id)) return false;
    q[id] = s;
    _changed();
    return true;
  }

  @override
  Future<void> finishQuiz(
    Group g,
    String period,
    int score,
    int correct,
  ) async {
    final q = quizOf[g.id]!;
    final id = QuizScore.docId(period, uid);
    final cur = q[id]!;
    // Comme les règles : une note finie ne peut que monter.
    if (cur.done && score <= cur.score) return;
    q[id] = QuizScore(
      uid: cur.uid,
      name: cur.name,
      period: cur.period,
      week: cur.week,
      month: cur.month,
      score: score,
      correct: correct,
      done: true,
    );
    _changed();
  }

  @override
  Stream<QuizScore?> myQuizScore(String gid, String period) =>
      _watch(() => quizOf[gid]?[QuizScore.docId(period, uid)]);

  @override
  Stream<List<QuizScore>> quizScores(
    String gid, {
    String? week,
    String? month,
  }) => _watch(
    () => [
      for (final s in (quizOf[gid] ?? const {}).values)
        if ((week == null || s.week == week) &&
            (month == null || s.month == month))
          s,
    ],
  );

  @override
  Future<int> quizCount(String gid) async => quizOf[gid]?.length ?? 0;

  @override
  Future<void> setMyName(Group g, String name) async {
    final m = membersOf[g.id]![uid]!;
    membersOf[g.id]![uid] = m.copyWith(name: name);
    _changed();
  }

  @override
  Future<void> setCircleHifz(
    Group g,
    int sura, {
    int from = 1,
    int to = 0,
    int perDay = 0,
    DateTime? start,
  }) async {
    final cur = groups[g.id]!;
    final f = circleHifzFields(cur, sura, from, to, perDay, start);
    groups[g.id] = cur.copyWith(
      hifzSura: sura,
      hifzFrom: f['hifzFrom']! as int,
      hifzTo: f['hifzTo']! as int,
      hifzPerDay: f['hifzPerDay']! as int,
      hifzStart: parseDay(f['hifzStart']),
      hifzRound: cur.hifzRound + 1,
    );
    _changed();
  }

  @override
  Future<void> setHifzDay(Group g, Member me, int day, bool learned) async {
    final cur = membersOf[g.id]![uid] ?? me;
    membersOf[g.id]![uid] = withLearned(g, cur, day, learned);
    _changed();
  }

  @override
  Future<void> setHifzDone(Group g, int sura) async {
    final m = membersOf[g.id]![uid]!;
    membersOf[g.id]![uid] = m.withHifz({...m.hifzDone, sura});
    _changed();
  }

  @override
  Future<void> setWeekVerse(Group g, int sura, int ayah, DateTime day) async {
    groups[g.id] = groups[g.id]!.copyWith(
      weekSura: sura,
      weekAyah: ayah,
      weekDay: day,
    );
    _changed();
  }
}
