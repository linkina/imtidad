import 'dart:math';

import '../../quran/divisions.dart';
import '../../quran/kfgqpc_document.dart';
import '../group_models.dart';

/// Un nouveau quiz chaque jour ou chaque semaine (choix de la créatrice).
enum QuizRhythm {
  daily,
  weekly;

  static QuizRhythm parse(Object? v) => v == 'daily' ? daily : weekly;
}

/// Niveau du quiz : il choisit les sourates d'où viennent les questions.
enum QuizLevel {
  beginner,
  medium,
  advanced;

  static QuizLevel parse(Object? v) =>
      values.where((l) => l.name == v).firstOrNull ?? beginner;

  /// Débutant : la Fatiha et le juz' 'Amma ; moyen : à partir de Ya-Sin ;
  /// avancé : tout le Coran.
  List<int> get suras => switch (this) {
    beginner => [1, for (var s = 78; s <= 114; s++) s],
    medium => [1, for (var s = 36; s <= 114; s++) s],
    advanced => [for (var s = 1; s <= 114; s++) s],
  };
}

const questionsPerQuiz = 10;
const secondsPerQuestion = 20;
const pointsPerAnswer = 10;
const maxSpeedBonus = 5;
const maxQuizScore = questionsPerQuiz * (pointsPerAnswer + maxSpeedBonus);

/// Points d'une réponse : 10 si elle est juste, plus jusqu'à 5 selon le
/// temps restant (sur [secondsPerQuestion]).
int answerPoints(bool correct, Duration left) {
  if (!correct) return 0;
  final ms = left.inMilliseconds.clamp(0, secondsPerQuestion * 1000);
  return pointsPerAnswer +
      (maxSpeedBonus * ms / (secondsPerQuestion * 1000)).floor();
}

/// Lundi de la semaine de [d].
DateTime weekStart(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

String weekKey(DateTime d) => 'w${dayString(weekStart(d))}';
String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Identifiant du quiz en cours : le jour ou la semaine.
String periodKey(QuizRhythm r, DateTime d) =>
    r == QuizRhythm.daily ? 'd${dayString(d)}' : weekKey(d);

/// Types de questions, toutes construites à partir du texte officiel et de
/// l'ordre du mushaf : aucune question n'est rédigée.
enum QuestionKind {
  /// Dans quelle sourate se trouve ce verset ?
  suraOfVerse,

  /// Quel verset vient juste après celui-ci ?
  nextVerse,

  /// Combien de versets compte la sourate X ?
  verseCount,

  /// Quelle sourate vient après la sourate X ?
  nextSura,

  /// Quel est le numéro de la sourate X ?
  suraNumber,

  /// Dans quel juz' commence la sourate X ?
  juzOfSura,
}

/// Une réponse proposée : un verset (affiché depuis le texte officiel), une
/// sourate (son nom) ou un nombre.
class QuizOption {
  const QuizOption.verse(int this.verse) : sura = null, number = null;
  const QuizOption.sura(int this.sura) : verse = null, number = null;
  const QuizOption.number(int this.number) : verse = null, sura = null;

  final int? verse;
  final int? sura;
  final int? number;

  @override
  bool operator ==(Object other) =>
      other is QuizOption &&
      other.verse == verse &&
      other.sura == sura &&
      other.number == number;

  @override
  int get hashCode => Object.hash(verse, sura, number);
}

class QuizQuestion {
  const QuizQuestion({
    required this.kind,
    required this.options,
    required this.answer,
    required this.refVerse,
    this.verse,
    this.sura,
  });

  final QuestionKind kind;

  /// Verset montré dans la question (index global).
  final int? verse;

  /// Sourate nommée dans la question.
  final int? sura;
  final List<QuizOption> options;

  /// Index de la bonne réponse dans [options].
  final int answer;

  /// Référence montrée après la réponse : index global du verset.
  final int refVerse;
}

/// Hachage stable (FNV-1a 32 bits) : le même sur le téléphone et sur le
/// web, pour que tous les membres aient les mêmes questions.
int stableHash(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Quiz du cercle pour une période : le même pour tous les membres
/// ([seed] = cercle + période). [divisions] peut manquer : pas de question
/// sur les juz' alors.
List<QuizQuestion> generateQuiz(
  QuranText text,
  QuranDivisions? divisions,
  String seed,
  QuizLevel level, {
  int count = questionsPerQuiz,
}) {
  final r = Random(stableHash(seed));
  final suras = level.suras;
  // Versets reconnaissables : texte unique dans tout le Coran et au moins
  // trois mots.
  final seen = <String, int>{};
  for (final v in text.allVerses) {
    seen[v.text] = (seen[v.text] ?? 0) + 1;
  }
  bool clear(int i) {
    final t = text.allVerses[i].text;
    return seen[t] == 1 && t.trim().split(RegExp(r'\s+')).length >= 3;
  }

  final kinds = [
    QuestionKind.suraOfVerse,
    QuestionKind.nextVerse,
    QuestionKind.verseCount,
    QuestionKind.nextSura,
    QuestionKind.suraNumber,
    if (divisions != null) QuestionKind.juzOfSura,
  ];
  final out = <QuizQuestion>[];
  final usedSuras = <int>{};
  var guard = 0;
  while (out.length < count && guard++ < 500) {
    // Les types tournent, dans un ordre mélangé.
    final kind = kinds[(out.length + r.nextInt(kinds.length)) % kinds.length];
    final q = _question(kind, text, divisions, suras, r, clear, usedSuras);
    if (q == null) continue;
    usedSuras.add(text.allVerses[q.refVerse].sura);
    out.add(q);
  }
  return out;
}

QuizQuestion? _question(
  QuestionKind kind,
  QuranText text,
  QuranDivisions? divisions,
  List<int> suras,
  Random r,
  bool Function(int) clear,
  Set<int> usedSuras,
) {
  final s = suras[r.nextInt(suras.length)];
  // Varier les sourates tant que c'est possible.
  if (usedSuras.contains(s) && usedSuras.length < suras.length ~/ 2) {
    return null;
  }
  final sura = text.suras[s - 1];
  final first = text.indexOf(s, 1);
  final n = sura.verses.length;

  List<int> otherSuras(int k) {
    final pool = suras.where((x) => x != s).toList()..shuffle(r);
    return pool.take(k).toList();
  }

  /// [correct] et trois nombres proches, différents et positifs.
  List<int>? nearNumbers(int correct, int max) {
    final set = <int>{correct};
    var tries = 0;
    while (set.length < 4 && tries++ < 50) {
      final d = r.nextInt(5) + 1;
      final v = r.nextBool() ? correct + d : correct - d;
      if (v >= 1 && v <= max) set.add(v);
    }
    return set.length == 4 ? set.toList() : null;
  }

  QuizQuestion build(
    List<QuizOption> correctFirst, {
    required int ref,
    int? verse,
    int? suraArg,
  }) {
    final options = [...correctFirst]..shuffle(r);
    return QuizQuestion(
      kind: kind,
      options: options,
      answer: options.indexOf(correctFirst.first),
      refVerse: ref,
      verse: verse,
      sura: suraArg,
    );
  }

  switch (kind) {
    case QuestionKind.suraOfVerse:
      final candidates = [
        for (var i = first; i < first + n; i++)
          if (clear(i)) i,
      ];
      if (candidates.isEmpty) return null;
      final v = candidates[r.nextInt(candidates.length)];
      return build(
        [QuizOption.sura(s), for (final o in otherSuras(3)) QuizOption.sura(o)],
        ref: v,
        verse: v,
      );
    case QuestionKind.nextVerse:
      if (n < 5) return null;
      final candidates = [
        for (var i = first; i < first + n - 1; i++)
          if (clear(i) && clear(i + 1)) i,
      ];
      if (candidates.isEmpty) return null;
      final v = candidates[r.nextInt(candidates.length)];
      final others = [
        for (var i = first; i < first + n; i++)
          if (i != v && i != v + 1 && clear(i)) i,
      ]..shuffle(r);
      if (others.length < 3) return null;
      return build(
        [
          QuizOption.verse(v + 1),
          for (final o in others.take(3)) QuizOption.verse(o),
        ],
        ref: v + 1,
        verse: v,
      );
    case QuestionKind.verseCount:
      final nums = nearNumbers(n, 300);
      if (nums == null) return null;
      return build(
        [for (final x in nums) QuizOption.number(x)],
        ref: first + n - 1,
        suraArg: s,
      );
    case QuestionKind.nextSura:
      if (s == 114) return null;
      final pool = [
        for (var x = 1; x <= 114; x++)
          if (x != s && x != s + 1) x,
      ]..shuffle(r);
      // Proposer des sourates voisines rend la question moins évidente.
      final near = pool.where((x) => (x - s).abs() <= 6).toList();
      final picks = [...near, ...pool.where((x) => !near.contains(x))];
      return build(
        [
          QuizOption.sura(s + 1),
          for (final o in picks.take(3)) QuizOption.sura(o),
        ],
        ref: text.indexOf(s + 1, 1),
        suraArg: s,
      );
    case QuestionKind.suraNumber:
      final nums = nearNumbers(s, 114);
      if (nums == null) return null;
      return build(
        [for (final x in nums) QuizOption.number(x)],
        ref: first,
        suraArg: s,
      );
    case QuestionKind.juzOfSura:
      final starts = divisions!.juzStarts;
      var juz = 1;
      for (var j = 0; j < starts.length; j++) {
        if (starts[j] <= first) juz = j + 1;
      }
      final nums = nearNumbers(juz, 30);
      if (nums == null) return null;
      return build(
        [for (final x in nums) QuizOption.number(x)],
        ref: first,
        suraArg: s,
      );
  }
}

/// Résultat d'un membre pour un quiz.
class QuizScore {
  const QuizScore({
    required this.uid,
    required this.name,
    required this.period,
    required this.week,
    required this.month,
    this.score = 0,
    this.correct = 0,
    this.done = false,
  });

  final String uid;
  final String name;
  final String period;
  final String week;
  final String month;
  final int score;
  final int correct;

  /// Faux tant que le quiz commencé n'est pas fini : il compte quand même
  /// comme joué (un seul essai).
  final bool done;

  static String docId(String period, String uid) => '${period}_$uid';

  Map<String, Object?> toMap() => {
    'uid': uid,
    'name': name,
    'period': period,
    'week': week,
    'month': month,
    'score': score,
    'correct': correct,
    'done': done,
  };

  factory QuizScore.fromMap(Map<String, dynamic> m) => QuizScore(
    uid: (m['uid'] as String?) ?? '',
    name: (m['name'] as String?) ?? '?',
    period: (m['period'] as String?) ?? '',
    week: (m['week'] as String?) ?? '',
    month: (m['month'] as String?) ?? '',
    score: (m['score'] as num?)?.toInt() ?? 0,
    correct: (m['correct'] as num?)?.toInt() ?? 0,
    done: (m['done'] as bool?) ?? false,
  );
}

/// Une ligne du classement du cercle.
typedef RankRow = ({String uid, String name, int score, int played});

/// Classement par note (somme des quiz de la période), puis nom. Les
/// membres partis n'y sont plus.
List<RankRow> quizRanking(Iterable<QuizScore> scores, Group g) {
  final by = <String, RankRow>{};
  for (final s in scores) {
    if (!g.memberUids.contains(s.uid)) continue;
    final cur = by[s.uid];
    by[s.uid] = (
      uid: s.uid,
      name: s.name,
      score: (cur?.score ?? 0) + s.score,
      played: (cur?.played ?? 0) + 1,
    );
  }
  return by.values.toList()..sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : a.name.compareTo(b.name);
  });
}
