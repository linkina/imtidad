import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'group_backend.dart';
import 'group_models.dart';

/// Cercles dans Firestore :
/// - `groups/{gid}` : nom, code, créatrice, découpage, khatma en cours,
///   liste des membres ;
/// - `groups/{gid}/members/{uid}` : nom affiché et parts terminées ;
/// - `groups/{gid}/parts/{round}_{n}` : qui a pris la part, terminée ou non ;
/// - `codes/{code}` : gid du cercle, pour rejoindre avec le code.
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
  CollectionReference<Map<String, dynamic>> _parts(String id) =>
      _g(id).collection('parts');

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
  Stream<List<Part>> parts(String id, int round) =>
      _parts(id)
          .where('round', isEqualTo: round)
          .snapshots()
          .map((s) => [for (final d in s.docs) Part.fromMap(d.data())]);

  @override
  Future<Group> create({
    required String name,
    required KhatmaSplit split,
    required String riwaya,
    required String memberName,
    GroupKind kind = GroupKind.free,
    int target = 0,
    int delayDays = 0,
    int total = 60,
  }) async {
    final ref = _groups.doc();
    for (var attempt = 0; ; attempt++) {
      final code = newGroupCode();
      final g = Group(
        id: ref.id,
        name: name,
        code: code,
        ownerUid: uid,
        split: split,
        riwaya: riwaya,
        round: kind.assigned ? 0 : 1,
        memberUids: [uid],
        kind: kind,
        target: target,
        delayDays: delayDays,
        total: total,
      );
      try {
        await _db.runTransaction((t) async {
          final codeRef = _db.collection('codes').doc(code);
          if ((await t.get(codeRef)).exists) throw StateError('code pris');
          t.set(ref, {...g.toMap(), 'createdAt': FieldValue.serverTimestamp()});
          t.set(codeRef, {'gid': ref.id});
          t.set(
            _members(ref.id).doc(uid),
            Member(uid: uid, name: memberName).toMap(),
          );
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

  @override
  Future<void> startRound(Group g, DateTime start, DateTime? deadline) =>
      _db.runTransaction((t) async {
        final snap = await t.get(_g(g.id));
        final data = snap.data();
        if (data == null) return;
        final cur = Group.fromMap(g.id, data);
        if (cur.round != g.round) return; // déjà lancée par quelqu'un
        t.update(_g(g.id), {
          'round': cur.round + 1,
          'roundMembers': cur.memberUids,
          'roundStart': start.millisecondsSinceEpoch,
          'deadline': deadline?.millisecondsSinceEpoch,
        });
      });

  Future<void> _createSlotPart(Group g, Part part, {bool count = false}) async {
    final ref = _parts(g.id).doc(Part.docId(g.round, part.number));
    try {
      await _db.runTransaction((t) async {
        if ((await t.get(ref)).exists) {
          throw const GroupException(GroupError.partTaken);
        }
        t.set(ref, part.toMap());
        if (count) {
          t.update(_members(g.id).doc(uid), {
            'doneCount': FieldValue.increment(1),
          });
        }
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const GroupException(GroupError.partTaken);
      }
      rethrow;
    }
  }

  @override
  Future<void> completeSlot(Group g, Slot slot, String memberName) =>
      _createSlotPart(
        g,
        Part(
          number: slot.number,
          round: g.round,
          uid: uid,
          name: memberName,
          done: true,
        ),
        count: true,
      );

  @override
  Future<void> takeOver(Group g, Slot slot, String memberName) =>
      _createSlotPart(
        g,
        Part(
          number: slot.number,
          round: g.round,
          uid: uid,
          name: memberName,
          takenFrom: slot.assignee,
        ),
      );

  @override
  Future<void> claim(Group g, int number, String memberName) async {
    final ref = _parts(g.id).doc(Part.docId(g.round, number));
    try {
      await _db.runTransaction((t) async {
        if ((await t.get(ref)).exists) {
          throw const GroupException(GroupError.partTaken);
        }
        t.set(
          ref,
          Part(
            number: number,
            round: g.round,
            uid: uid,
            name: memberName,
          ).toMap(),
        );
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const GroupException(GroupError.partTaken);
      }
      rethrow;
    }
  }

  @override
  Future<void> release(Group g, Part p) =>
      _parts(g.id).doc(Part.docId(p.round, p.number)).delete();

  @override
  Future<void> setDone(Group g, Part p, bool done) async {
    if (p.done == done) return;
    final batch = _db.batch()
      ..update(_parts(g.id).doc(Part.docId(p.round, p.number)), {'done': done})
      ..update(_members(g.id).doc(p.uid), {
        'doneCount': FieldValue.increment(done ? 1 : -1),
      });
    await batch.commit();
  }

  @override
  Future<void> nextRound(Group g) => _g(g.id).update({'round': g.round + 1});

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
    final pending = await _parts(g.id)
        .where('round', isEqualTo: g.round)
        .where('uid', isEqualTo: who)
        .get();
    final batch = _db.batch();
    for (final d in pending.docs) {
      if (d.data()['done'] != true) batch.delete(d.reference);
    }
    batch
      ..delete(_members(g.id).doc(who))
      ..update(_g(g.id), {
        'memberUids': FieldValue.arrayRemove([who]),
      });
    await batch.commit();
  }

  @override
  Future<void> rename(Group g, String name) => _g(g.id).update({'name': name});

  @override
  Future<void> setLeaderboard(Group g, bool on) =>
      _g(g.id).update({'leaderboard': on});

  @override
  Future<void> delete(Group g) async {
    // Les sous-collections d'abord : les règles ne les autorisent plus une
    // fois le cercle supprimé.
    for (final sub in [_parts(g.id), _members(g.id)]) {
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
  Future<void> setMyName(Group g, String name) async {
    final mine = await _parts(g.id).where('uid', isEqualTo: uid).get();
    final batch = _db.batch()..update(_members(g.id).doc(uid), {'name': name});
    for (final d in mine.docs) {
      batch.update(d.reference, {'name': name});
    }
    await batch.commit();
  }
}
