import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'group_backend.dart';
import 'group_models.dart';
import 'quiz/quiz_models.dart';
import 'quiz/written_question.dart';

/// Cercles dans Firestore :
/// - `groups/{gid}` : nom, code, créatrice, rythme, début et numéro de la
///   khatma en cours, liste des membres ;
/// - `groups/{gid}/members/{uid}` : nom affiché et jours lus ;
/// - `codes/{code}` : gid du cercle, pour rejoindre avec le code ;
/// - `groups/{gid}/quizScores`, `quizSets` (questions figées par période)
///   et `circleQuestions` (questions écrites par la créatrice) ;
/// - `quizQuestions/{id}` : banque de questions (admin et testeurs).
/// Les anciens cercles ont aussi une sous-collection `parts` (parts
/// réparties), qui n'est plus lue et qu'on efface avec le cercle.
/// Les droits sont vérifiés par les règles (firestore.rules).
class FirestoreGroupBackend implements GroupBackend {
  FirestoreGroupBackend([FirebaseFirestore? db, FirebaseAuth? auth])
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  @override
  String get uid => _auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection('groups');
  DocumentReference<Map<String, dynamic>> _g(String id) => _groups.doc(id);
  CollectionReference<Map<String, dynamic>> _members(String id) =>
      _g(id).collection('members');
  CollectionReference<Map<String, dynamic>> _quiz(String id) =>
      _g(id).collection('quizScores');
  CollectionReference<Map<String, dynamic>> _sets(String id) =>
      _g(id).collection('quizSets');
  CollectionReference<Map<String, dynamic>> _circleQ(String id) =>
      _g(id).collection('circleQuestions');
  CollectionReference<Map<String, dynamic>> get _bank =>
      _db.collection('quizQuestions');

  @override
  Stream<List<Group>> myGroups() => _groups
      .where('memberUids', arrayContains: uid)
      .snapshots()
      .map((s) => [for (final d in s.docs) Group.fromMap(d.id, d.data())]);

  @override
  Stream<Group?> group(String id) => _g(id)
      .snapshots()
      .map((d) {
        final data = d.data();
        if (data == null) return null;
        final g = Group.fromMap(d.id, data);
        return g.memberUids.contains(uid) ? g : null;
      })
      .handleError((Object _) {}, test: (e) => e is FirebaseException);

  @override
  Stream<List<Member>> members(String id) =>
      _members(id)
          .snapshots()
          .map((s) => [for (final d in s.docs) Member.fromMap(d.id, d.data())]);

  @override
  Future<Group> create({
    required String name,
    required String riwaya,
    required String memberName,
    required Pace pace,
    required int total,
    required DateTime startDay,
  }) async {
    final ref = _groups.doc();
    for (var attempt = 0; ; attempt++) {
      final code = newGroupCode();
      final g = Group(
        id: ref.id,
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
      try {
        await _db.runTransaction((t) async {
          final codeRef = _db.collection('codes').doc(code);
          if ((await t.get(codeRef)).exists) throw StateError('code pris');
          t.set(ref, {...g.toMap(), 'createdAt': FieldValue.serverTimestamp()});
          t.set(codeRef, {'gid': ref.id});
          t.set(_members(ref.id).doc(uid), {
            'name': memberName,
            'doneCount': 0,
          });
        });
        return g;
      } on StateError {
        if (attempt > 5) rethrow;
      }
    }
  }

  @override
  Future<Group> join(String code, String memberName) async {
    final c = await _db.collection('codes').doc(code).get();
    final gid = c.data()?['gid'] as String?;
    if (gid == null) throw const GroupException(GroupError.unknownCode);
    // Déjà membre (code ressaisi sans avoir quitté le cercle) : on l'ouvre
    // sans rien réécrire. Les règles refuseraient un second ajout, et ce
    // refus passerait pour un cercle plein.
    if (await _mine(gid) case final g?) return g;
    final batch = _db.batch()
      ..update(_g(gid), {
        'memberUids': FieldValue.arrayUnion([uid]),
      })
      ..set(_members(gid).doc(uid), {'name': memberName, 'doneCount': 0});
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      // Les règles refusent au-delà de [maxMembers].
      if (e.code == 'permission-denied') {
        throw const GroupException(GroupError.full);
      }
      rethrow;
    }
    final g = await _g(gid).get();
    return Group.fromMap(gid, g.data()!);
  }

  /// Le cercle [gid] si j'en suis membre, sinon null (les règles ne le
  /// laissent lire qu'à ses membres).
  Future<Group?> _mine(String gid) async {
    try {
      final data = (await _g(gid).get()).data();
      if (data == null) return null;
      final g = Group.fromMap(gid, data);
      return g.memberUids.contains(uid) ? g : null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  @override
  Future<void> convert(Group g, Pace pace, int total, DateTime startDay) =>
      _db.runTransaction((t) async {
        final snap = await t.get(_g(g.id));
        final data = snap.data();
        if (data == null || !Group.fromMap(g.id, data).legacy) return;
        t.update(_g(g.id), {
          'kind': Group.togetherKind,
          'paceUnit': pace.unit.name,
          'perDay': pace.perDay,
          'total': total,
          'startDay': dayString(startDay),
          // Les khatmas déjà terminées restent comptées.
          'round': Group.fromMap(g.id, data).round,
        });
      });

  @override
  Future<void> nextKhatma(Group g, DateTime startDay) =>
      _db.runTransaction((t) async {
        final snap = await t.get(_g(g.id));
        final data = snap.data();
        if (data == null) return;
        final cur = Group.fromMap(g.id, data);
        if (cur.round != g.round) return; // déjà lancée
        t.update(_g(g.id), {
          'round': cur.round + 1,
          'startDay': dayString(startDay),
        });
      });

  @override
  Future<void> setRead(Group g, Member me, int day, bool read) =>
      _db.runTransaction((t) async {
        final ref = _members(g.id).doc(uid);
        final snap = await t.get(ref);
        final data = snap.data();
        final cur = data == null ? me : Member.fromMap(uid, data);
        t.update(ref, withRead(g, cur, day, read).toMap()..remove('name'));
      });

  @override
  Future<void> leave(Group g) async {
    final others = g.memberUids.where((u) => u != uid).toList();
    if (others.isEmpty) return delete(g);
    // La créatrice qui part confie le cercle au membre suivant.
    if (g.isOwner(uid)) await _g(g.id).update({'ownerUid': others.first});
    await _remove(g, uid);
  }

  @override
  Future<void> removeMember(Group g, String who) => _remove(g, who);

  Future<void> _remove(Group g, String who) async {
    final batch = _db.batch()
      ..delete(_members(g.id).doc(who))
      ..update(_g(g.id), {
        'memberUids': FieldValue.arrayRemove([who]),
      });
    await batch.commit();
  }

  @override
  Future<void> rename(Group g, String name) => _g(g.id).update({'name': name});

  @override
  Future<void> delete(Group g) async {
    // Les sous-collections d'abord : les règles ne les autorisent plus une
    // fois le cercle supprimé.
    for (final sub in [
      _g(g.id).collection('parts'),
      _quiz(g.id),
      _sets(g.id),
      _circleQ(g.id),
      _members(g.id),
    ]) {
      final docs = await sub.get();
      for (var i = 0; i < docs.docs.length; i += 400) {
        final batch = _db.batch();
        for (final d in docs.docs.skip(i).take(400)) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    final batch = _db.batch()
      ..delete(_db.collection('codes').doc(g.code))
      ..delete(_g(g.id));
    await batch.commit();
  }

  @override
  Future<void> setMyName(Group g, String name) =>
      _members(g.id).doc(uid).update({'name': name});

  @override
  Future<void> setQuizSettings(Group g, QuizSettings s) => _g(g.id).update({
    'quizRhythm': s.rhythm.name,
    'quizLevel': s.level.name,
    'quizSource': s.source.name,
    'quizTheme': s.theme,
    'quizLang': s.lang,
  });

  @override
  Future<List<String>> quizSet(
    Group g,
    String setId,
    List<String> Function() pick,
  ) async {
    final ref = _sets(g.id).doc(setId);
    List<String> read(Map<String, dynamic> m) => [
      for (final id in (m['ids'] as List?) ?? const []) '$id',
    ];
    try {
      return await _db.runTransaction((t) async {
        final cur = await t.get(ref);
        if (cur.data() case final m?) return read(m);
        final ids = pick();
        t.set(ref, {'ids': ids, 'at': FieldValue.serverTimestamp()});
        return ids;
      });
    } on FirebaseException {
      // Créée entre-temps par un autre membre (les règles refusent la
      // modification) : on relit.
      final doc = await ref.get();
      return read(doc.data() ?? const {});
    }
  }

  List<WrittenQuestion> _questions(QuerySnapshot<Map<String, dynamic>> s) =>
      [for (final d in s.docs) WrittenQuestion.fromMap(d.id, d.data())]
        ..sort((a, b) => a.id.compareTo(b.id));

  @override
  Stream<List<WrittenQuestion>> circleQuestions(String gid) =>
      _circleQ(gid).snapshots().map(_questions);

  @override
  Future<List<WrittenQuestion>> loadCircleQuestions(String gid) async =>
      _questions(await _circleQ(gid).get());

  @override
  Future<void> saveCircleQuestion(Group g, WrittenQuestion q) {
    final data = {...q.toCircleMap(), 'authorUid': uid};
    if (q.id.isEmpty) {
      return _circleQ(g.id)
          .add({...data, 'createdAt': FieldValue.serverTimestamp()});
    }
    return _circleQ(g.id).doc(q.id).update(data);
  }

  @override
  Future<void> deleteCircleQuestion(Group g, String id) =>
      _circleQ(g.id).doc(id).delete();

  @override
  Stream<List<WrittenQuestion>> bankQuestions({required bool all}) =>
      (all ? _bank : _bank.where('status', isEqualTo: 'validated'))
          .snapshots()
          .map(_questions);

  @override
  Future<List<WrittenQuestion>> validatedBank(String lang) async => _questions(
    await _bank
        .where('status', isEqualTo: 'validated')
        .where('lang', isEqualTo: lang)
        .get(),
  );

  @override
  Future<String> saveBankQuestion(WrittenQuestion q) async {
    if (q.id.isEmpty) {
      final ref = await _bank.add({
        ...q.toBankMap(),
        'authorUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    }
    // L'autrice d'origine reste la même.
    final data = q.toBankMap()..remove('authorUid');
    await _bank.doc(q.id).update(data);
    return q.id;
  }

  @override
  Future<void> deleteBankQuestion(String id) => _bank.doc(id).delete();

  @override
  Future<void> flagBankQuestion(String id) =>
      _bank.doc(id).update({'reported': true});

  @override
  Future<bool> startQuiz(Group g, QuizScore s) async {
    final ref = _quiz(g.id).doc(QuizScore.docId(s.period, uid));
    try {
      return await _db.runTransaction((t) async {
        if ((await t.get(ref)).exists) return false;
        t.set(ref, {...s.toMap(), 'at': FieldValue.serverTimestamp()});
        return true;
      });
    } on FirebaseException catch (e) {
      // Les règles refusent un second essai.
      if (e.code == 'permission-denied') return false;
      rethrow;
    }
  }

  @override
  Future<void> finishQuiz(Group g, String period, int score, int correct) =>
      _quiz(g.id)
          .doc(QuizScore.docId(period, uid))
          .update({'score': score, 'correct': correct, 'done': true});

  @override
  Stream<QuizScore?> myQuizScore(String gid, String period) =>
      _quiz(gid)
          .doc(QuizScore.docId(period, uid))
          .snapshots()
          .map((d) => d.data() == null ? null : QuizScore.fromMap(d.data()!));

  @override
  Stream<List<QuizScore>> quizScores(
    String gid, {
    String? week,
    String? month,
  }) {
    Query<Map<String, dynamic>> q = _quiz(gid);
    if (week != null) q = q.where('week', isEqualTo: week);
    if (month != null) q = q.where('month', isEqualTo: month);
    return q.snapshots().map(
      (s) => [for (final d in s.docs) QuizScore.fromMap(d.data())],
    );
  }

  @override
  Future<int> quizCount(String gid) async =>
      (await _quiz(gid).count().get()).count ?? 0;

  @override
  Future<void> setCircleHifz(
    Group g,
    int sura, {
    int from = 1,
    int to = 0,
    int perDay = 0,
    DateTime? start,
  }) => _g(g.id).update({
    ...circleHifzFields(g, sura, from, to, perDay, start),
    'hifzRound': FieldValue.increment(1),
  });

  @override
  Future<void> setHifzDay(Group g, Member me, int day, bool learned) =>
      _db.runTransaction((t) async {
        final ref = _members(g.id).doc(uid);
        final snap = await t.get(ref);
        final data = snap.data();
        final cur = data == null ? me : Member.fromMap(uid, data);
        final next = withLearned(g, cur, day, learned);
        t.update(ref, {
          'hifzRound': next.hifzRound,
          'hifzDays': (next.hifzDays.toList()..sort()),
        });
      });

  @override
  Future<void> setHifzDone(Group g, int sura) =>
      _members(g.id).doc(uid).update({
        'hifzDone': FieldValue.arrayUnion([sura]),
      });

  @override
  Future<void> setWeekVerse(Group g, int sura, int ayah, DateTime day) => _g(
    g.id,
  ).update({'weekSura': sura, 'weekAyah': ayah, 'weekDay': dayString(day)});
}
