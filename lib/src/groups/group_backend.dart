import 'dart:async';
import 'dart:math';

import 'group_models.dart';

/// Erreurs prévues, affichées avec un message clair.
enum GroupError { unknownCode, full, partTaken, offline }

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

  /// Parts prises dans la khatma numéro [round].
  Stream<List<Part>> parts(String id, int round);

  /// [kind] : type de cercle. Pour une répartition automatique, la khatma
  /// démarre plus tard ([startRound]).
  Future<Group> create({
    required String name,
    required KhatmaSplit split,
    required String riwaya,
    required String memberName,
    GroupKind kind = GroupKind.free,
    int target = 0,
    int delayDays = 0,
    int total = 60,
  });

  /// Lance la khatma suivante avec les membres actuels, si personne ne l'a
  /// fait entre-temps (la khatma en cours est toujours [g.round]).
  Future<void> startRound(Group g, DateTime start, DateTime? deadline);

  /// Tranche lue par la personne à qui elle était confiée.
  Future<void> completeSlot(Group g, Slot slot, String memberName);

  /// Lire à la place : reprend une tranche en retard ou sans lecteur.
  Future<void> takeOver(Group g, Slot slot, String memberName);

  /// Rejoint le cercle du [code] ; [GroupException] si le code n'existe pas
  /// ou si le cercle est plein.
  Future<Group> join(String code, String memberName);

  /// Prend la part [number] ; [GroupError.partTaken] si quelqu'un l'a prise
  /// juste avant.
  Future<void> claim(Group g, int number, String memberName);

  /// Rend une part (la sienne, ou n'importe laquelle pour la créatrice).
  Future<void> release(Group g, Part p);
  Future<void> setDone(Group g, Part p, bool done);

  /// Passe à la khatma suivante (quand tout est terminé).
  Future<void> nextRound(Group g);

  /// Quitte le cercle ; les parts non terminées redeviennent libres. La
  /// créatrice confie le cercle au membre suivant ; seule, elle le supprime.
  Future<void> leave(Group g);

  // Réservé à la créatrice.
  Future<void> removeMember(Group g, String uid);
  Future<void> rename(Group g, String name);
  Future<void> setLeaderboard(Group g, bool on);
  Future<void> delete(Group g);

  Future<void> setMyName(Group g, String name);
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

  /// gid → docId → part.
  final partsOf = <String, Map<String, Part>>{};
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
  Stream<List<Part>> parts(String id, int round) => _watch(
    () => (partsOf[id] ?? const {}).values
        .where((p) => p.round == round)
        .toList(),
  );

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
    String code;
    do {
      code = newGroupCode(_random);
    } while (groups.values.any((g) => g.code == code));
    final g = Group(
      id: 'g${_next++}',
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
    groups[g.id] = g;
    membersOf[g.id] = {uid: Member(uid: uid, name: memberName)};
    partsOf[g.id] = {};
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
  Future<void> startRound(Group g, DateTime start, DateTime? deadline) async {
    final cur = groups[g.id]!;
    if (cur.round != g.round) return;
    groups[g.id] = cur.copyWith(
      round: cur.round + 1,
      roundMembers: cur.memberUids,
      roundStart: start.millisecondsSinceEpoch,
      deadline: deadline?.millisecondsSinceEpoch,
      clearDeadline: deadline == null,
    );
    _changed();
  }

  @override
  Future<void> completeSlot(Group g, Slot slot, String memberName) async {
    final parts = partsOf[g.id]!;
    final id = Part.docId(g.round, slot.number);
    if (parts.containsKey(id)) {
      throw const GroupException(GroupError.partTaken);
    }
    parts[id] = Part(
      number: slot.number,
      round: g.round,
      uid: uid,
      name: memberName,
      done: true,
    );
    _bump(g.id, uid, 1);
    _changed();
  }

  @override
  Future<void> takeOver(Group g, Slot slot, String memberName) async {
    final parts = partsOf[g.id]!;
    final id = Part.docId(g.round, slot.number);
    if (parts.containsKey(id)) {
      throw const GroupException(GroupError.partTaken);
    }
    parts[id] = Part(
      number: slot.number,
      round: g.round,
      uid: uid,
      name: memberName,
      takenFrom: slot.assignee,
    );
    _changed();
  }

  void _bump(String gid, String who, int by) {
    final m = membersOf[gid]![who];
    if (m == null) return;
    membersOf[gid]![who] = Member(
      uid: m.uid,
      name: m.name,
      doneCount: max(0, m.doneCount + by),
    );
  }

  @override
  Future<void> claim(Group g, int number, String memberName) async {
    final parts = partsOf[g.id]!;
    final id = Part.docId(g.round, number);
    if (parts.containsKey(id)) {
      throw const GroupException(GroupError.partTaken);
    }
    parts[id] = Part(
      number: number,
      round: g.round,
      uid: uid,
      name: memberName,
    );
    _changed();
  }

  @override
  Future<void> release(Group g, Part p) async {
    partsOf[g.id]!.remove(Part.docId(p.round, p.number));
    _changed();
  }

  @override
  Future<void> setDone(Group g, Part p, bool done) async {
    if (p.done == done) return;
    partsOf[g.id]![Part.docId(p.round, p.number)] = p.copyWith(done: done);
    _bump(g.id, p.uid, done ? 1 : -1);
    _changed();
  }

  @override
  Future<void> nextRound(Group g) async {
    groups[g.id] = g.copyWith(round: g.round + 1);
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
    partsOf[g.id]!.removeWhere(
      (_, p) => p.uid == who && p.round == cur.round && !p.done,
    );
    _changed();
  }

  @override
  Future<void> rename(Group g, String name) async {
    groups[g.id] = groups[g.id]!.copyWith(name: name);
    _changed();
  }

  @override
  Future<void> setLeaderboard(Group g, bool on) async {
    groups[g.id] = groups[g.id]!.copyWith(leaderboard: on);
    _changed();
  }

  @override
  Future<void> delete(Group g) async {
    groups.remove(g.id);
    membersOf.remove(g.id);
    partsOf.remove(g.id);
    _changed();
  }

  @override
  Future<void> setMyName(Group g, String name) async {
    final m = membersOf[g.id]![uid]!;
    membersOf[g.id]![uid] = Member(
      uid: uid,
      name: name,
      doneCount: m.doneCount,
    );
    partsOf[g.id]!.updateAll(
      (_, p) => p.uid == uid ? p.copyWith(name: name) : p,
    );
    _changed();
  }
}
