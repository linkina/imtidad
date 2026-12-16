import 'dart:math';

/// Unité de la portion lue chaque jour par tout le cercle.
enum PaceUnit {
  juz,
  hizb,
  page;

  static PaceUnit? parse(Object? v) =>
      values.where((u) => u.name == v).firstOrNull;
}

/// Rythme de la khatma ensemble : [perDay] unités par jour.
class Pace {
  const Pace(this.unit, this.perDay);

  final PaceUnit unit;
  final int perDay;

  static const juz = Pace(PaceUnit.juz, 1);
  static const hizb = Pace(PaceUnit.hizb, 1);
  static const hizb2 = Pace(PaceUnit.hizb, 2);

  @override
  bool operator ==(Object other) =>
      other is Pace && other.unit == unit && other.perDay == perDay;

  @override
  int get hashCode => Object.hash(unit, perDay);
}

/// Rythmes proposés à la création (choix de Sarah) ; les pages se
/// choisissent dans [pagesPerDayChoices].
const paceChoices = [Pace.juz, Pace.hizb, Pace.hizb2];
const pagesPerDayChoices = [2, 5, 10, 20];

/// Nombre d'unités dans une khatma : 30 juz', 60 hizb, ou les pages du
/// mushaf de la riwaya ([pageCount]).
int unitsIn(PaceUnit unit, int pageCount) => switch (unit) {
  PaceUnit.juz => 30,
  PaceUnit.hizb => 60,
  PaceUnit.page => pageCount,
};

/// Jour civil (sans heure), au format `AAAA-MM-JJ`.
String dayString(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime? parseDay(Object? s) {
  if (s is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// Jours civils de [from] à [to] (0 le même jour), sans effet des
/// changements d'heure.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Un cercle (famille, amies, halaqa) : tout le monde lit la même portion
/// le même jour, et chacun fait sa propre khatma complète. Personne ne lit
/// à la place d'un autre.
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.code,
    required this.ownerUid,
    required this.riwaya,
    required this.round,
    required this.memberUids,
    this.kind = togetherKind,
    this.pace = Pace.juz,
    this.total = 30,
    this.startDay,
    this.legacySplit,
    this.quizRhythm = 'weekly',
    this.quizLevel = 'beginner',
    this.quizSource = 'quran',
    this.quizTheme = 'all',
    this.quizLang = '',
    this.hifzSura = 0,
    this.weekSura = 0,
    this.weekAyah = 0,
    this.weekDay,
  });

  /// Hifz du cercle : sourate à mémoriser choisie par la créatrice (0 :
  /// aucune).
  final int hifzSura;

  /// Verset de la semaine (sourate et numéro dans la riwaya du cercle ; 0 :
  /// aucun), choisi le [weekDay].
  final int weekSura;
  final int weekAyah;
  final DateTime? weekDay;

  /// 'quran' (questions automatiques), 'bank' (banque validée) ou 'circle'
  /// (questions écrites dans le cercle). Voir QuizSource.
  final String quizSource;

  /// Thème des questions de la banque, ou 'all' pour un quiz général.
  final String quizTheme;

  /// Langue des questions de la banque ('ar', 'fr', 'en') ; vide tant que la
  /// créatrice ne l'a pas choisie.
  final String quizLang;

  /// Quiz du cercle : 'daily' ou 'weekly' (voir QuizRhythm).
  final String quizRhythm;

  /// 'beginner', 'medium' ou 'advanced' (voir QuizLevel).
  final String quizLevel;

  /// Seul type de cercle désormais. Les anciens cercles (parts réparties
  /// entre les membres) ont un autre type ou aucun : ils sont convertis
  /// par la créatrice à l'ouverture.
  static const togetherKind = 'together';

  final String id;
  final String name;

  /// Code d'invitation (6 caractères).
  final String code;
  final String ownerUid;

  /// 'hafs' ou 'warsh' : riwaya choisie par la créatrice.
  final String riwaya;

  /// Numéro de la khatma en cours (1, 2, 3…).
  final int round;
  final List<String> memberUids;

  final String kind;
  final Pace pace;

  /// Unités dans la khatma (30 juz', 60 hizb ou les pages du mushaf).
  final int total;

  /// Premier jour de la khatma en cours.
  final DateTime? startDay;

  /// Ancien cercle : découpage d'origine ('juz' ou 'hizb'), pour choisir le
  /// rythme de la conversion.
  final String? legacySplit;

  /// Ancien cercle à convertir.
  bool get legacy => kind != togetherKind || startDay == null;

  int get completedKhatmas => round <= 1 ? 0 : round - 1;

  bool isOwner(String uid) => uid == ownerUid;

  /// Jours de la khatma.
  int get totalDays => (total / pace.perDay).ceil();

  /// Jour de la khatma le [today] (1 = premier jour) : 0 ou moins avant le
  /// début, plus que [totalDays] une fois finie.
  int dayOn(DateTime today) =>
      startDay == null ? 0 : daysBetween(startDay!, today) + 1;

  bool finishedOn(DateTime today) => dayOn(today) > totalDays;

  /// Unités du jour [day] (1 à [totalDays]).
  (int, int) portion(int day) {
    final from = (day - 1) * pace.perDay + 1;
    return (from, min(day * pace.perDay, total));
  }

  /// Dernier jour à lire le [today] : aujourd'hui, ou le dernier jour de la
  /// khatma si elle est finie.
  int lastDueDay(DateTime today) => min(dayOn(today), totalDays);

  Map<String, Object?> toMap() => {
    'name': name,
    'code': code,
    'ownerUid': ownerUid,
    'riwaya': riwaya,
    'round': round,
    'memberUids': memberUids,
    'kind': kind,
    'paceUnit': pace.unit.name,
    'perDay': pace.perDay,
    'total': total,
    'startDay': startDay == null ? null : dayString(startDay!),
    'quizRhythm': quizRhythm,
    'quizLevel': quizLevel,
    'quizSource': quizSource,
    'quizTheme': quizTheme,
    if (quizLang.isNotEmpty) 'quizLang': quizLang,
    if (hifzSura > 0) 'hifzSura': hifzSura,
    if (weekSura > 0) ...{
      'weekSura': weekSura,
      'weekAyah': weekAyah,
      'weekDay': weekDay == null ? null : dayString(weekDay!),
    },
  };

  factory Group.fromMap(String id, Map<String, dynamic> m) {
    final unit = PaceUnit.parse(m['paceUnit']);
    final perDay = (m['perDay'] as num?)?.toInt() ?? 1;
    return Group(
      id: id,
      name: (m['name'] as String?) ?? '',
      code: (m['code'] as String?) ?? '',
      ownerUid: (m['ownerUid'] as String?) ?? '',
      riwaya: (m['riwaya'] as String?) ?? 'hafs',
      round: max(1, (m['round'] as num?)?.toInt() ?? 1),
      memberUids: [
        for (final u in (m['memberUids'] as List?) ?? const []) '$u',
      ],
      kind: (m['kind'] as String?) ?? 'free',
      pace: unit == null ? Pace.juz : Pace(unit, max(1, perDay)),
      total: (m['total'] as num?)?.toInt() ?? 30,
      startDay: parseDay(m['startDay']),
      legacySplit: m['split'] as String?,
      quizRhythm: m['quizRhythm'] == 'daily' ? 'daily' : 'weekly',
      quizLevel: (m['quizLevel'] as String?) ?? 'beginner',
      quizSource: (m['quizSource'] as String?) ?? 'quran',
      quizTheme: (m['quizTheme'] as String?) ?? 'all',
      quizLang: (m['quizLang'] as String?) ?? '',
      hifzSura: (m['hifzSura'] as num?)?.toInt() ?? 0,
      weekSura: (m['weekSura'] as num?)?.toInt() ?? 0,
      weekAyah: (m['weekAyah'] as num?)?.toInt() ?? 0,
      weekDay: parseDay(m['weekDay']),
    );
  }

  Group copyWith({
    String? name,
    String? ownerUid,
    int? round,
    List<String>? memberUids,
    String? kind,
    Pace? pace,
    int? total,
    DateTime? startDay,
    String? quizRhythm,
    String? quizLevel,
    String? quizSource,
    String? quizTheme,
    String? quizLang,
    int? hifzSura,
    int? weekSura,
    int? weekAyah,
    DateTime? weekDay,
  }) => Group(
    id: id,
    name: name ?? this.name,
    code: code,
    ownerUid: ownerUid ?? this.ownerUid,
    riwaya: riwaya,
    round: round ?? this.round,
    memberUids: memberUids ?? this.memberUids,
    kind: kind ?? this.kind,
    pace: pace ?? this.pace,
    total: total ?? this.total,
    startDay: startDay ?? this.startDay,
    legacySplit: legacySplit,
    quizRhythm: quizRhythm ?? this.quizRhythm,
    quizLevel: quizLevel ?? this.quizLevel,
    quizSource: quizSource ?? this.quizSource,
    quizTheme: quizTheme ?? this.quizTheme,
    quizLang: quizLang ?? this.quizLang,
    hifzSura: hifzSura ?? this.hifzSura,
    weekSura: weekSura ?? this.weekSura,
    weekAyah: weekAyah ?? this.weekAyah,
    weekDay: weekDay ?? this.weekDay,
  );
}

/// Rythme donné à un ancien cercle converti : 1 hizb par jour s'il était
/// partagé en hizb, sinon 1 juz' par jour.
Pace legacyPace(Group g) => g.legacySplit == 'hizb' ? Pace.hizb : Pace.juz;

/// Un membre du cercle : le nom qu'il a choisi et les jours lus de la
/// khatma en cours.
class Member {
  const Member({
    required this.uid,
    required this.name,
    this.doneCount = 0,
    this.readRound = 0,
    this.readDays = const {},
    this.hifzDone = const {},
  });

  final String uid;
  final String name;

  /// Portions lues, toutes khatmas confondues.
  final int doneCount;

  /// Khatma à laquelle [readDays] se rapporte.
  final int readRound;
  final Set<int> readDays;

  /// Sourates du hifz du cercle validées par le tasmi3.
  final Set<int> hifzDone;

  /// Même fiche avec d'autres sourates validées.
  Member withHifz(Set<int> suras) => Member(
    uid: uid,
    name: name,
    doneCount: doneCount,
    readRound: readRound,
    readDays: readDays,
    hifzDone: suras,
  );

  /// Jours lus dans la khatma [round].
  Set<int> daysIn(int round) => readRound == round ? readDays : const {};

  bool hasRead(int round, int day) => daysIn(round).contains(day);

  /// A lu toutes les portions de la khatma de [g].
  bool finished(Group g) => daysIn(g.round).length >= g.totalDays;

  Map<String, Object?> toMap() => {
    'name': name,
    'doneCount': doneCount,
    'readRound': readRound,
    'readDays': (readDays.toList()..sort()),
    if (hifzDone.isNotEmpty) 'hifzDone': (hifzDone.toList()..sort()),
  };

  factory Member.fromMap(String uid, Map<String, dynamic> m) => Member(
    uid: uid,
    name: (m['name'] as String?) ?? '?',
    doneCount: (m['doneCount'] as num?)?.toInt() ?? 0,
    readRound: (m['readRound'] as num?)?.toInt() ?? 0,
    readDays: {
      for (final d in (m['readDays'] as List?) ?? const [])
        if (d is num) d.toInt(),
    },
    hifzDone: {
      for (final d in (m['hifzDone'] as List?) ?? const [])
        if (d is num) d.toInt(),
    },
  );
}

/// Jours de la khatma passés et pas encore lus par [m] (aujourd'hui exclu).
List<int> lateDays(Group g, Member m, DateTime today) {
  final last = min(g.dayOn(today) - 1, g.totalDays);
  final read = m.daysIn(g.round);
  return [
    for (var d = 1; d <= last; d++)
      if (!read.contains(d)) d,
  ];
}

/// Jours à lire par [m] : les retards puis la portion d'aujourd'hui.
List<int> dueDays(Group g, Member m, DateTime today) {
  final day = g.dayOn(today);
  return [
    ...lateDays(g, m, today),
    if (day >= 1 && day <= g.totalDays && !m.hasRead(g.round, day)) day,
  ];
}

/// Série du cercle : jours consécutifs où tous les membres ont lu la
/// portion, en comptant aujourd'hui si tout le monde a déjà lu, sinon à
/// partir d'hier.
int circleStreak(Group g, Iterable<Member> members, DateTime today) {
  final list = members.where((m) => g.memberUids.contains(m.uid)).toList();
  if (list.isEmpty) return 0;
  bool all(int day) => list.every((m) => m.hasRead(g.round, day));
  var day = g.lastDueDay(today);
  if (day >= 1 && !all(day) && day == g.dayOn(today)) day--;
  var n = 0;
  while (day >= 1 && all(day)) {
    n++;
    day--;
  }
  return n;
}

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

/// Ce qu'il reste à lire à une personne dans un cercle (gardé sur le
/// téléphone pour l'Accueil et les rappels).
class PendingItem {
  const PendingItem(
    this.unit,
    this.from,
    this.to, [
    this.deadline,
    this.remindBefore = 24 * 60,
  ]);

  final PaceUnit unit;
  final int from, to;

  /// Échéance (millisecondes), ou null : la khatma ensemble n'en a pas, le
  /// rappel est quotidien.
  final int? deadline;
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
    final unit = PaceUnit.parse(m['unit'] ?? m['split']);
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

/// Portion d'aujourd'hui encore à lire par [uid] (pour l'Accueil et le
/// rappel quotidien). Les portions en retard se rattrapent librement : on
/// ne les rappelle pas.
List<PendingItem> pendingFor(
  Group g,
  Iterable<Member> members,
  String uid,
  DateTime today,
) {
  if (g.legacy) return const [];
  final day = g.dayOn(today);
  if (day < 1 || day > g.totalDays) return const [];
  final me = members.where((m) => m.uid == uid).firstOrNull;
  if (me == null || me.hasRead(g.round, day)) return const [];
  final (from, to) = g.portion(day);
  return [PendingItem(g.pace.unit, from, to)];
}
