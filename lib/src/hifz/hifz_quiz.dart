import 'dart:math';

import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import 'hifz_store.dart';

/// Types de questions du quiz.
enum QuizKind {
  /// Le début du verset est affiché ; il faut choisir sa fin.
  complete,

  /// Un verset est affiché ; il faut choisir le verset qui le suit.
  next,

  /// Un verset est affiché ; il faut dire de quelle sourate il vient.
  sura,
}

/// Une question. Les textes coraniques affichés sont toujours des versets
/// officiels entiers, ou leurs mots coupés à un espace : rien n'est écrit
/// ni modifié par l'app.
class QuizQuestion {
  const QuizQuestion({
    required this.kind,
    required this.index,
    required this.prompt,
    required this.options,
    required this.answer,
  });

  final QuizKind kind;

  /// Verset concerné (index global), noté dans le journal en cas d'erreur.
  final int index;

  /// Texte affiché en question.
  final String prompt;

  /// Réponses proposées : texte coranique, sauf pour [QuizKind.sura]
  /// (noms de sourates).
  final List<String> options;

  /// Position de la bonne réponse dans [options].
  final int answer;
}

/// Nombre de questions du quiz du jour.
const quizLength = 15;

/// Au-delà, un verset est trop long pour être lu confortablement dans une
/// réponse.
const _maxWords = 30;

/// Nombre d'occurrences de chaque texte de verset (certains versets se
/// répètent mot pour mot : une question sur eux serait ambiguë).
final _repeats = Expando<Map<String, int>>();

int _occurrences(QuranText text, String verse) {
  final m = _repeats[text] ??= () {
    final r = <String, int>{};
    for (final v in text.allVerses) {
      r[v.text] = (r[v.text] ?? 0) + 1;
    }
    return r;
  }();
  return m[verse] ?? 0;
}

List<String> _words(Verse v) =>
    v.text.split(' ').where((w) => w.trim().isNotEmpty).toList();

/// Quiz tiré des versets mémorisés de [r] : les erreurs du journal d'abord,
/// puis les versets les moins bien sus, puis les autres au hasard. Les
/// versets déjà demandés aujourd'hui ne reviennent que s'il n'en reste pas
/// assez d'autres.
List<QuizQuestion> buildQuiz(
  HifzStore store,
  Riwaya r,
  QuranText text, {
  Random? random,
  int length = quizLength,
}) {
  final rng = random ?? Random();
  final cards = store.cards(r);
  if (cards.isEmpty) return const [];
  final errors = store.errors(r).map((e) => e.index).toList();
  final rest = cards.keys.where((i) => !errors.contains(i)).toList()
    ..shuffle(rng)
    ..sort((a, b) => cards[a]!.box.compareTo(cards[b]!.box));
  final asked = store.quizAskedToday(r);
  final all = [...errors.where(cards.containsKey), ...rest];
  final order = [
    ...all.where((i) => !asked.contains(i)),
    ...all.where(asked.contains),
  ];

  // Réserve de réponses fausses : les versets mémorisés, ou à défaut tout
  // le texte.
  final pool = cards.keys.length >= 8
      ? cards.keys.toList()
      : [for (var i = 0; i < text.allVerses.length; i++) i];

  final out = <QuizQuestion>[];
  // Départ au hasard, pour qu'un verset qui revient change de question.
  var turn = rng.nextInt(QuizKind.values.length);
  for (final i in order) {
    if (out.length >= length) break;
    for (var k = 0; k < QuizKind.values.length; k++) {
      final kind = QuizKind.values[(turn + k) % QuizKind.values.length];
      final q = _question(kind, i, text, cards, pool, rng);
      if (q != null) {
        out.add(q);
        turn++;
        break;
      }
    }
  }
  // Peu de versets mémorisés : on repasse sur les mêmes avec d'autres
  // types de questions.
  var extra = 0;
  while (out.length < length && extra < length * 3 && order.isNotEmpty) {
    final i = order[extra % order.length];
    final kind = QuizKind.values[(extra + 1) % QuizKind.values.length];
    final q = _question(kind, i, text, cards, pool, rng);
    if (q != null && !out.any((o) => o.index == q.index && o.kind == q.kind)) {
      out.add(q);
    }
    extra++;
  }
  return out;
}

QuizQuestion? _question(
  QuizKind kind,
  int i,
  QuranText text,
  Map<int, HifzCard> cards,
  List<int> pool,
  Random rng,
) {
  final v = text.allVerses[i];
  switch (kind) {
    case QuizKind.complete:
      final w = _words(v);
      if (w.length < 4 || w.length > _maxWords) return null;
      final cut = w.length ~/ 2;
      final start = w.sublist(0, cut).join(' ');
      final answer = w.sublist(cut).join(' ');
      final wrong = _pick(rng, pool, 3, (j) {
        if (j == i) return null;
        // Un verset qui commence pareil pourrait aussi compléter le début.
        if (text.allVerses[j].text.startsWith('$start ')) return null;
        final o = _words(text.allVerses[j]);
        if (o.length < 4 || o.length > _maxWords) return null;
        final end = o.sublist(o.length ~/ 2).join(' ');
        return end == answer ? null : end;
      });
      if (wrong.length < 3) return null;
      return _shuffled(kind, i, '$start …', answer, wrong, rng);
    case QuizKind.next:
      final n = i + 1;
      if (n >= text.allVerses.length ||
          text.allVerses[n].sura != v.sura ||
          !cards.containsKey(n) ||
          _occurrences(text, v.text) > 1 ||
          _words(v).length > _maxWords ||
          _words(text.allVerses[n]).length > _maxWords) {
        return null;
      }
      final answer = text.allVerses[n].text;
      final wrong = _pick(rng, pool, 3, (j) {
        if (j == i || j == n) return null;
        final o = text.allVerses[j];
        if (_words(o).length > _maxWords || o.text == answer) return null;
        return o.text;
      });
      if (wrong.length < 3) return null;
      return _shuffled(kind, i, v.text, answer, wrong, rng);
    case QuizKind.sura:
      if (_words(v).length > _maxWords || _occurrences(text, v.text) > 1) {
        return null;
      }
      final answer = suraName(v.sura);
      final suras = {for (final j in pool) text.allVerses[j].sura}
        ..remove(v.sura);
      final candidates = suras.length >= 3
          ? suras.toList()
          : [
              for (var s = 1; s <= 114; s++)
                if (s != v.sura) s,
            ];
      candidates.shuffle(rng);
      return _shuffled(kind, i, v.text, answer, [
        for (final s in candidates.take(3)) suraName(s),
      ], rng);
  }
}

/// Jusqu'à [n] réponses fausses distinctes tirées de [pool].
List<String> _pick(
  Random rng,
  List<int> pool,
  int n,
  String? Function(int) make,
) {
  final out = <String>{};
  for (var tries = 0; tries < 60 && out.length < n; tries++) {
    final s = make(pool[rng.nextInt(pool.length)]);
    if (s != null) out.add(s);
  }
  return out.toList();
}

QuizQuestion _shuffled(
  QuizKind kind,
  int index,
  String prompt,
  String answer,
  List<String> wrong,
  Random rng,
) {
  final options = [answer, ...wrong]..shuffle(rng);
  return QuizQuestion(
    kind: kind,
    index: index,
    prompt: prompt,
    options: options,
    answer: options.indexOf(answer),
  );
}
