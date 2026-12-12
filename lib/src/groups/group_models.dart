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
  });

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

  int get completedKhatmas => round - 1;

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
  );

  Group copyWith({
    String? name,
    int? round,
    List<String>? memberUids,
    bool? leaderboard,
  }) => Group(
    id: id,
    name: name ?? this.name,
    code: code,
    ownerUid: ownerUid,
    split: split,
    riwaya: riwaya,
    round: round ?? this.round,
    memberUids: memberUids ?? this.memberUids,
    leaderboard: leaderboard ?? this.leaderboard,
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
  });

  /// 1 à 30 (juz') ou 1 à 60 (hizb).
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
  };

  factory Part.fromMap(Map<String, dynamic> m) => Part(
    number: (m['number'] as num).toInt(),
    round: (m['round'] as num).toInt(),
    uid: (m['uid'] as String?) ?? '',
    name: (m['name'] as String?) ?? '?',
    done: (m['done'] as bool?) ?? false,
  );

  Part copyWith({bool? done}) => Part(
    number: number,
    round: round,
    uid: uid,
    name: name,
    done: done ?? this.done,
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
