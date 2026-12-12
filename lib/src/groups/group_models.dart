import 'dart:math';

/// Découpage de la khatma de groupe.
enum KhatmaSplit {
  juz(30),
  hizb(60);

  const KhatmaSplit(this.parts);

  /// Nombre de parts dans une khatma.
  final int parts;

  static KhatmaSplit parse(Object? v) =>
      v == 'hizb' ? KhatmaSplit.hizb : KhatmaSplit.juz;
}

/// Type de cercle.
enum GroupKind {
  /// Parts juz'/hizb prises librement (fonctionnement d'origine).
  free,

  /// Khatma du jour : 60 hizb répartis, avant le Fajr du lendemain.
  daily,

  /// Khatma de la semaine : 60 hizb répartis, en 7 jours.
  weekly,

  /// Entrée libre : pages réparties selon le nombre de membres.
  open;

  static GroupKind parse(Object? v) =>
      values.where((k) => k.name == v).firstOrNull ?? free;

  /// Répartition automatique des parts (tous sauf [free]).
  bool get assigned => this != free;
}

/// Un cercle (famille, amies, halaqa).
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.code,
    required this.ownerUid,
    required this.split,
    required this.riwaya,
    required this.round,
    required this.memberUids,
    this.leaderboard = false,
    this.kind = GroupKind.free,
    this.target = 0,
    this.delayDays = 0,
    this.total = 60,
    this.roundMembers = const [],
    this.roundStart,
    this.deadline,
  });

  final GroupKind kind;

  /// Khatma du jour ou de la semaine : nombre de personnes pour démarrer.
  final int target;

  /// Entrée libre : délai en jours (0 = sans limite).
  final int delayDays;

  /// Nombre d'unités à répartir : 60 hizb, ou les pages du mushaf.
  final int total;

  /// Membres de la khatma en cours, dans l'ordre de répartition.
  final List<String> roundMembers;

  /// Début et échéance de la khatma en cours (millisecondes).
  final int? roundStart;
  final int? deadline;

  /// En attente du nombre de personnes (khatma du jour ou de la semaine).
  bool get waiting => kind.assigned && round == 0;

  bool lateAt(DateTime now) =>
      deadline != null && now.millisecondsSinceEpoch > deadline!;

  final String id;
  final String name;

  /// Code d'invitation (6 caractères).
  final String code;
  final String ownerUid;
  final KhatmaSplit split;

  /// 'hafs' ou 'warsh' : riwaya choisie par la créatrice, pour ouvrir le
  /// bon texte depuis une part.
  final String riwaya;

  /// Numéro de la khatma en cours (1, 2, 3…). Les khatmas terminées sont
  /// [round] - 1.
  final int round;
  final List<String> memberUids;

  /// Classement facultatif, désactivé par défaut.
  final bool leaderboard;

  int get completedKhatmas => round <= 1 ? 0 : round - 1;

  bool isOwner(String uid) => uid == ownerUid;

  Map<String, Object?> toMap() => {
    'name': name,
    'code': code,
    'ownerUid': ownerUid,
    'split': split.name,
    'riwaya': riwaya,
    'round': round,
    'memberUids': memberUids,
    'leaderboard': leaderboard,
    'kind': kind.name,
    'target': target,
    'delayDays': delayDays,
    'total': total,
    'roundMembers': roundMembers,
    'roundStart': roundStart,
    'deadline': deadline,
  };

  factory Group.fromMap(String id, Map<String, dynamic> m) => Group(
    id: id,
    name: (m['name'] as String?) ?? '',
    code: (m['code'] as String?) ?? '',
    ownerUid: (m['ownerUid'] as String?) ?? '',
    split: KhatmaSplit.parse(m['split']),
    riwaya: (m['riwaya'] as String?) ?? 'hafs',
    round: (m['round'] as num?)?.toInt() ?? 1,
    memberUids: [for (final u in (m['memberUids'] as List?) ?? const []) '$u'],
    leaderboard: (m['leaderboard'] as bool?) ?? false,
    kind: GroupKind.parse(m['kind']),
    target: (m['target'] as num?)?.toInt() ?? 0,
    delayDays: (m['delayDays'] as num?)?.toInt() ?? 0,
    total: (m['total'] as num?)?.toInt() ?? 60,
    roundMembers: [
      for (final u in (m['roundMembers'] as List?) ?? const []) '$u',
    ],
    roundStart: (m['roundStart'] as num?)?.toInt(),
    deadline: (m['deadline'] as num?)?.toInt(),
  );

  Group copyWith({
    String? name,
    String? ownerUid,
    int? round,
    List<String>? memberUids,
    bool? leaderboard,
    List<String>? roundMembers,
    int? roundStart,
    int? deadline,
    bool clearDeadline = false,
  }) => Group(
    id: id,
    name: name ?? this.name,
    code: code,
    ownerUid: ownerUid ?? this.ownerUid,
    split: split,
    riwaya: riwaya,
    round: round ?? this.round,
    memberUids: memberUids ?? this.memberUids,
    leaderboard: leaderboard ?? this.leaderboard,
    kind: kind,
    target: target,
    delayDays: delayDays,
    total: total,
    roundMembers: roundMembers ?? this.roundMembers,
    roundStart: roundStart ?? this.roundStart,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
  );
}

/// Un membre du cercle : seulement le nom qu'il a choisi et son total de
/// parts terminées.
class Member {
  const Member({required this.uid, required this.name, this.doneCount = 0});

  final String uid;
  final String name;
  final int doneCount;

  Map<String, Object?> toMap() => {'name': name, 'doneCount': doneCount};

  factory Member.fromMap(String uid, Map<String, dynamic> m) => Member(
    uid: uid,
    name: (m['name'] as String?) ?? '?',
    doneCount: (m['doneCount'] as num?)?.toInt() ?? 0,
  );
}

/// Une part (juz' ou hizb) de la khatma en cours, prise par un membre.
class Part {
  const Part({
    required this.number,
    required this.round,
    required this.uid,
    required this.name,
    this.done = false,
    this.takenFrom,
  });

  /// Part reprise : uid de la personne à qui elle était confiée.
  final String? takenFrom;

  /// 1 à 30 (juz') ou 1 à 60 (hizb) ; pour une répartition automatique,
  /// numéro de la tranche.
  final int number;
  final int round;
  final String uid;
  final String name;
  final bool done;

  /// Identifiant du document : une khatma = une série de documents, donc
  /// passer à la suivante n'efface rien.
  static String docId(int round, int number) => '${round}_$number';

  Map<String, Object?> toMap() => {
    'number': number,
    'round': round,
    'uid': uid,
    'name': name,
    'done': done,
    'takenFrom': ?takenFrom,
  };

  factory Part.fromMap(Map<String, dynamic> m) => Part(
    number: (m['number'] as num).toInt(),
    round: (m['round'] as num).toInt(),
    uid: (m['uid'] as String?) ?? '',
    name: (m['name'] as String?) ?? '?',
    done: (m['done'] as bool?) ?? false,
    takenFrom: m['takenFrom'] as String?,
  );

  Part copyWith({bool? done, String? name}) => Part(
    number: number,
    round: round,
    uid: uid,
    name: name ?? this.name,
    done: done ?? this.done,
    takenFrom: takenFrom,
  );
}

/// État de la khatma en cours.
class KhatmaProgress {
  KhatmaProgress(this.split, Iterable<Part> parts)
    : byNumber = {for (final p in parts) p.number: p};

  final KhatmaSplit split;
  final Map<int, Part> byNumber;

  int get total => split.parts;
  int get taken => byNumber.length;
  int get done => byNumber.values.where((p) => p.done).length;
  int get free => total - taken;
  double get ratio => done / total;
  bool get complete => done == total;

  /// Parts de [uid], dans l'ordre.
  List<Part> partsOf(String uid) =>
      byNumber.values.where((p) => p.uid == uid).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  /// Parts de [uid] pas encore terminées.
  List<Part> pendingOf(String uid) =>
      partsOf(uid).where((p) => !p.done).toList();

  /// Première part libre, ou null.
  int? get firstFree {
    for (var n = 1; n <= total; n++) {
      if (!byNumber.containsKey(n)) return n;
    }
    return null;
  }
}

/// Classement : parts terminées (toutes khatmas), puis nom. Jamais de
/// hasanat.
List<Member> ranking(Iterable<Member> members) =>
    members.toList()..sort((a, b) {
      final c = b.doneCount.compareTo(a.doneCount);
      return c != 0 ? c : a.name.compareTo(b.name);
    });

/// Lettres sans ambiguïté (pas de O/0, I/1/L).
const codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const codeLength = 6;

String newGroupCode([Random? random]) {
  final r = random ?? Random.secure();
  return String.fromCharCodes(
    List.generate(
      codeLength,
      (_) => codeAlphabet.codeUnitAt(r.nextInt(codeAlphabet.length)),
    ),
  );
}

/// Met en forme ce que l'utilisatrice tape (minuscules, espaces, tirets),
/// ou null si ce n'est pas un code possible.
String? normalizeCode(String input) {
  final c = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  if (c.length != codeLength) return null;
  for (final ch in c.split('')) {
    if (!codeAlphabet.contains(ch)) return null;
  }
  return c;
}

const maxNameLength = 30;
const maxGroupNameLength = 40;
const maxMembers = 60;

/// Nom nettoyé (espaces en trop retirés), ou null s'il est vide.
String? cleanName(String input, {int max = maxNameLength}) {
  final n = input.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (n.isEmpty) return null;
  return n.length > max ? n.substring(0, max) : n;
}

// ---- Répartition automatique ----

/// Découpe [total] unités en [n] tranches contiguës (les premières ont une
/// unité de plus si besoin). Au plus [total] tranches.
List<(int, int)> chunks(int total, int n) {
  final k = n.clamp(1, total);
  final base = total ~/ k, extra = total % k;
  final out = <(int, int)>[];
  var from = 1;
  for (var i = 0; i < k; i++) {
    final size = base + (i < extra ? 1 : 0);
    out.add((from, from + size - 1));
    from += size;
  }
  return out;
}

/// Une tranche de la khatma en cours et la personne à qui elle est confiée.
class Slot {
  const Slot(this.number, this.from, this.to, this.assignee);

  final int number;
  final int from, to;
  final String assignee;
}

/// Tranches de la khatma en cours : chaque membre de la khatma reçoit une
/// tranche, qui tourne d'une khatma à l'autre.
List<Slot> slotsOf(Group g) {
  final members = g.roundMembers;
  if (!g.kind.assigned || g.round < 1 || members.isEmpty) return const [];
  final cs = chunks(g.total, members.length);
  return [
    for (var i = 0; i < cs.length; i++)
      Slot(
        i + 1,
        cs[i].$1,
        cs[i].$2,
        members[(i + g.round - 1) % members.length],
      ),
  ];
}

/// État d'une tranche, d'après les documents de parts.
class SlotState {
  SlotState(this.slot, this.part, this.group, this.now);

  final Slot slot;
  final Part? part;
  final Group group;
  final DateTime now;

  bool get done => part?.done ?? false;

  /// Personne qui lit la tranche : celle qui l'a reprise, sinon celle à qui
  /// elle est confiée.
  String get reader => part?.uid ?? slot.assignee;

  bool get takenOver => part?.takenFrom != null;

  /// La personne prévue n'est plus dans le cercle.
  bool get orphan => !group.memberUids.contains(slot.assignee);

  /// En retard (échéance passée) ou sans lecteur : un autre membre peut la
  /// lire à la place.
  bool get available => part == null && (group.lateAt(now) || orphan);

  bool get late => !done && group.lateAt(now);
}

List<SlotState> slotStates(Group g, Iterable<Part> parts, DateTime now) {
  final byNumber = {for (final p in parts) p.number: p};
  return [for (final s in slotsOf(g)) SlotState(s, byNumber[s.number], g, now)];
}

/// La khatma suivante peut-elle démarrer ?
/// - khatma du jour ou de la semaine pas encore lancée : quand le nombre de
///   personnes est atteint ;
/// - ensuite : quand toutes les tranches sont lues et, pour le jour et la
///   semaine, l'échéance de la précédente arrivée.
bool canStartNext(Group g, Iterable<Part> parts, DateTime now) {
  if (!g.kind.assigned) return false;
  if (g.round == 0) return g.memberUids.length >= g.target;
  final states = slotStates(g, parts, now);
  if (states.isEmpty || !states.every((s) => s.done)) return false;
  if (g.kind == GroupKind.open) return true;
  return g.deadline == null || now.millisecondsSinceEpoch >= g.deadline!;
}

/// Début et échéance de la khatma suivante. [nextFajr] donne le Fajr qui
/// suit un instant (selon la ville de la personne qui lance la khatma).
(DateTime start, DateTime? deadline) nextRoundTimes(
  Group g,
  DateTime now,
  DateTime Function(DateTime after) nextFajr,
) {
  final prev = g.deadline == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(g.deadline!);
  final start = prev != null && prev.isAfter(now) ? prev : now;
  return switch (g.kind) {
    // Avant le Fajr qui suit la prochaine nuit (au moins 6 h de lecture).
    GroupKind.daily => (start, nextFajr(start.add(const Duration(hours: 6)))),
    GroupKind.weekly => (start, start.add(const Duration(days: 7))),
    GroupKind.open => (
      start,
      g.delayDays == 0 ? null : start.add(Duration(days: g.delayDays)),
    ),
    GroupKind.free => (start, null),
  };
}

/// Nombre de personnes proposé pour la khatma du jour ou de la semaine
/// (diviseurs de 60 : tranches égales).
const targetChoices = [5, 6, 10, 12, 15, 20, 30, 60];
const delayChoices = [3, 7, 14, 0];

/// Unité de lecture d'une part.
enum PartUnit { juz, hizb, page }

PartUnit slotUnit(Group g) => switch (g.kind) {
  GroupKind.free => g.split == KhatmaSplit.juz ? PartUnit.juz : PartUnit.hizb,
  GroupKind.open => PartUnit.page,
  _ => PartUnit.hizb,
};

/// Ce qu'il reste à lire à une personne dans un cercle.
class PendingItem {
  const PendingItem(
    this.unit,
    this.from,
    this.to, [
    this.deadline,
    this.remindBefore = 24 * 60,
  ]);

  final PartUnit unit;
  final int from, to;

  /// Échéance (millisecondes), ou null.
  final int? deadline;

  /// Rappel avant l'échéance, en minutes : 3 h pour la khatma du jour,
  /// la veille sinon.
  final int remindBefore;

  Map<String, Object?> toMap() => {
    'unit': unit.name,
    'from': from,
    'to': to,
    'deadline': deadline,
    'remindBefore': remindBefore,
  };

  static PendingItem? fromMap(Map<Object?, Object?> m) {
    // Ancien format : {split, number}.
    final unit = PartUnit.values
        .where((u) => u.name == (m['unit'] ?? m['split']))
        .firstOrNull;
    final from = (m['from'] ?? m['number']) as num?;
    if (unit == null || from == null) return null;
    return PendingItem(
      unit,
      from.toInt(),
      ((m['to'] ?? from) as num).toInt(),
      (m['deadline'] as num?)?.toInt(),
      (m['remindBefore'] as num?)?.toInt() ?? 24 * 60,
    );
  }
}

/// Parts encore à lire par [uid] dans le cercle [g].
List<PendingItem> pendingFor(
  Group g,
  Iterable<Part> parts,
  String uid,
  DateTime now,
) {
  final unit = slotUnit(g);
  if (!g.kind.assigned) {
    return [
      for (final p in KhatmaProgress(g.split, parts).pendingOf(uid))
        PendingItem(unit, p.number, p.number),
    ];
  }
  return [
    for (final st in slotStates(g, parts, now))
      if (st.reader == uid && !st.done)
        PendingItem(
          unit,
          st.slot.from,
          st.slot.to,
          g.deadline,
          g.kind == GroupKind.daily ? 180 : 24 * 60,
        ),
  ];
}

/// Parts lues et nombre de parts de la khatma en cours.
(int, int) groupProgress(Group g, Iterable<Part> parts, DateTime now) {
  if (!g.kind.assigned) {
    final p = KhatmaProgress(g.split, parts);
    return (p.done, p.total);
  }
  final states = slotStates(g, parts, now);
  return (states.where((s) => s.done).length, states.length);
}
