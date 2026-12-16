import 'dart:math';
import 'dart:ui' show TextDirection;

import '../group_models.dart';
import 'quiz_models.dart';

/// D'où viennent les questions du quiz d'un cercle.
enum QuizSource {
  /// Questions construites automatiquement depuis le texte officiel (lot B).
  quran,

  /// Banque de questions rédigées par l'admin et ses testeurs, validées par
  /// l'admin.
  bank,

  /// Questions écrites par la créatrice du cercle, visibles seulement dans
  /// le cercle (non relues par Imtidad).
  circle;

  static QuizSource parse(Object? v) =>
      values.where((s) => s.name == v).firstOrNull ?? quran;
}

/// Thème d'une question de la banque. « all » (quiz général) n'est pas un
/// thème de question, seulement un choix du cercle.
enum QuizTheme {
  quran,
  sira,
  prophets,
  aqida,
  fiqh,
  hadith,
  other;

  static QuizTheme parse(Object? v) =>
      values.where((t) => t.name == v).firstOrNull ?? other;
}

/// Thème choisi par le cercle : un thème, ou « all » pour un quiz général.
const quizThemeAll = 'all';

const quizLangs = ['ar', 'fr', 'en'];

/// Limites communes à l'app et aux règles Firestore.
const maxQuestionText = 300;
const maxOptionText = 150;
const maxReferenceText = 300;
const minOptions = 2;
const maxOptions = 4;

/// Il faut au moins ce nombre de questions pour lancer un quiz écrit.
const minWrittenQuestions = 3;

enum QuestionStatus {
  draft,
  validated;

  static QuestionStatus parse(Object? v) =>
      v == 'validated' ? validated : draft;
}

/// Une question rédigée par une personne (banque ou cercle). L'app ne
/// génère jamais ces textes : elle les affiche tels qu'ils ont été écrits.
class WrittenQuestion {
  const WrittenQuestion({
    this.id = '',
    required this.text,
    required this.options,
    required this.answer,
    this.reference = '',
    this.theme = QuizTheme.other,
    this.level = QuizLevel.beginner,
    this.lang = 'fr',
    this.status = QuestionStatus.draft,
    this.authorUid = '',
    this.authorName = '',
    this.reported = false,
  });

  /// Signalée par un joueur : retirée du jeu jusqu'à ce que l'admin la
  /// relise et l'enregistre de nouveau.
  final bool reported;

  final String id;
  final String text;
  final List<String> options;

  /// Index de la bonne réponse dans [options].
  final int answer;

  /// Source (livre, hadith avec son numéro, verset…). Obligatoire dans la
  /// banque.
  final String reference;

  final QuizTheme theme;
  final QuizLevel level;
  final String lang;
  final QuestionStatus status;
  final String authorUid;
  final String authorName;

  bool get validated => status == QuestionStatus.validated;

  /// Champs d'une question de la banque.
  Map<String, Object?> toBankMap() => {
    'text': text,
    'options': options,
    'answer': answer,
    'reference': reference,
    'theme': theme.name,
    'level': level.name,
    'lang': lang,
    'status': status.name,
    'authorUid': authorUid,
    'authorName': authorName,
    'reported': false,
  };

  /// Champs d'une question écrite dans un cercle.
  Map<String, Object?> toCircleMap() => {
    'text': text,
    'options': options,
    'answer': answer,
    'reference': reference,
    'authorUid': authorUid,
  };

  factory WrittenQuestion.fromMap(String id, Map<String, dynamic> m) {
    final options = [for (final o in (m['options'] as List?) ?? const []) '$o'];
    return WrittenQuestion(
      id: id,
      text: (m['text'] as String?) ?? '',
      options: options,
      answer: ((m['answer'] as num?)?.toInt() ?? 0).clamp(
        0,
        max(0, options.length - 1),
      ),
      reference: (m['reference'] as String?) ?? '',
      theme: QuizTheme.parse(m['theme']),
      level: QuizLevel.parse(m['level']),
      lang: quizLangs.contains(m['lang']) ? m['lang'] as String : '',
      status: QuestionStatus.parse(m['status']),
      authorUid: (m['authorUid'] as String?) ?? '',
      authorName: (m['authorName'] as String?) ?? '',
      reported: (m['reported'] as bool?) ?? false,
    );
  }

  WrittenQuestion copyWith({
    String? id,
    QuestionStatus? status,
    bool? reported,
  }) => WrittenQuestion(
    id: id ?? this.id,
    text: text,
    options: options,
    answer: answer,
    reference: reference,
    theme: theme,
    level: level,
    lang: lang,
    status: status ?? this.status,
    authorUid: authorUid,
    authorName: authorName,
    reported: reported ?? this.reported,
  );

  /// Erreur de saisie, ou null si la question peut être enregistrée.
  /// [needReference] : obligatoire dans la banque.
  QuestionProblem? check({required bool needReference}) {
    if (text.trim().isEmpty) return QuestionProblem.noText;
    if (text.length > maxQuestionText) return QuestionProblem.tooLong;
    if (options.length < minOptions || options.length > maxOptions) {
      return QuestionProblem.options;
    }
    if (options.any((o) => o.trim().isEmpty || o.length > maxOptionText)) {
      return QuestionProblem.options;
    }
    if (options.map((o) => o.trim()).toSet().length != options.length) {
      return QuestionProblem.duplicate;
    }
    if (answer < 0 || answer >= options.length) return QuestionProblem.answer;
    if (reference.length > maxReferenceText) return QuestionProblem.tooLong;
    if (needReference && reference.trim().length < 3) {
      return QuestionProblem.reference;
    }
    return null;
  }
}

enum QuestionProblem { noText, tooLong, options, duplicate, answer, reference }

/// Réglages du quiz d'un cercle.
typedef QuizSettings = ({
  QuizRhythm rhythm,
  QuizLevel level,
  QuizSource source,
  String theme,
  String lang,
});

/// Identifiant de la série de questions figée pour une période : le premier
/// membre qui joue la fixe, les autres jouent les mêmes questions.
String quizSetId(String period, QuizSource source, String theme, String lang) =>
    switch (source) {
      QuizSource.bank => '${period}_bank_${theme}_$lang',
      QuizSource.circle => '${period}_circle',
      QuizSource.quran => '${period}_quran',
    };

/// Questions de la banque qui conviennent au cercle : validées, dans la
/// langue choisie, du thème choisi (ou de tous), d'un niveau inférieur ou
/// égal à celui du cercle.
List<WrittenQuestion> bankCandidates(
  Iterable<WrittenQuestion> all, {
  required String theme,
  required String lang,
  required QuizLevel level,
}) => [
  for (final q in all)
    if (q.validated &&
        !q.reported &&
        q.lang == lang &&
        (theme == quizThemeAll || q.theme.name == theme) &&
        q.level.index <= level.index)
      q,
];

/// Choisit au plus [questionsPerQuiz] questions, toujours les mêmes pour une
/// même graine. Les options gardent l'ordre écrit par l'autrice.
List<String> pickQuestionIds(Iterable<String> ids, String seed) {
  final sorted = ids.toList()..sort();
  final rnd = Random(stableHash(seed));
  sorted.shuffle(rnd);
  return sorted.take(questionsPerQuiz).toList();
}

/// Points au plus pour une réponse.
const maxAnswerPoints = pointsPerAnswer + maxSpeedBonus;

/// Langue des questions de la banque pour ce cercle (français tant que la
/// créatrice n'a rien choisi).
String quizLangOf(Group g) =>
    quizLangs.contains(g.quizLang) ? g.quizLang : 'fr';

/// Sens d'écriture d'un texte saisi : celui de sa première lettre.
TextDirection textDirectionOf(String text) {
  for (final c in text.runes) {
    if ((c >= 0x0590 && c <= 0x08FF) || (c >= 0xFB1D && c <= 0xFEFC)) {
      return TextDirection.rtl;
    }
    if ((c >= 0x41 && c <= 0x5A) ||
        (c >= 0x61 && c <= 0x7A) ||
        (c >= 0xC0 && c <= 0x24F)) {
      return TextDirection.ltr;
    }
  }
  return TextDirection.ltr;
}
