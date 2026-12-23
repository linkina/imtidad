import 'quran_repository.dart';
import 'similar_verses.g.dart';

/// Suite de versets (index globaux, bornes comprises).
typedef VerseRange = ({int first, int last});

/// Un passage et le passage qui lui ressemble.
typedef SimilarLink = ({VerseRange own, VerseRange other});

final _links = <Riwaya, Map<int, List<SimilarLink>>>{};

/// Passages similaires (متشابهات) de chaque verset, dans les deux sens.
Map<int, List<SimilarLink>> _linksOf(Riwaya riwaya) =>
    _links.putIfAbsent(riwaya, () {
      final data = switch (riwaya) {
        Riwaya.hafs => hafsSimilarLinks,
        Riwaya.warsh => warshSimilarLinks,
      };
      final result = <int, List<SimilarLink>>{};
      void add(VerseRange own, VerseRange other) {
        for (var i = own.first; i <= own.last; i++) {
          (result[i] ??= []).add((own: own, other: other));
        }
      }

      for (var k = 0; k < data.length; k += 4) {
        final a = (first: data[k], last: data[k + 1]);
        final b = (first: data[k + 2], last: data[k + 3]);
        add(a, b);
        add(b, a);
      }
      for (final e in result.entries) {
        final all = e.value;
        // Un même verset peut être cité seul et dans un passage plus long :
        // le passage le plus long suffit.
        result[e.key] = [
          for (final l in all)
            if (!all.any(
              (o) =>
                  o.other != l.other &&
                  o.other.first <= l.other.first &&
                  l.other.last <= o.other.last,
            ))
              l,
        ]..sort((x, y) => x.other.first.compareTo(y.other.first));
      }
      return result;
    });

bool hasSimilarVerses(Riwaya riwaya, int index) =>
    _linksOf(riwaya).containsKey(index);

List<SimilarLink> similarVerses(Riwaya riwaya, int index) =>
    _linksOf(riwaya)[index] ?? const [];

/// Place d'un mot dans la comparaison de deux passages.
enum WordMatch {
  /// Le même mot des deux côtés.
  same,

  /// Mot différent, en plus ou en moins dans la partie qui se ressemble.
  different,

  /// Reste du passage, hors de la partie qui se ressemble.
  outside,
}

final _letter = RegExp(r'\p{Lo}', unicode: true);

/// Lettres d'un mot, pour comparer seulement (jamais affichées). Les
/// voyelles sont ignorées ; l'alif suscrit compte comme un alif.
String _wordKey(String word) {
  final out = StringBuffer();
  for (final rune in word.runes) {
    final c = String.fromCharCode(rune);
    if (rune == 0x0670 ||
        c == 'ٱ' ||
        // Formes d'alif du texte Warsh.
        (rune >= 0x0870 && rune <= 0x0882)) {
      out.write('ا');
    } else if (_letter.hasMatch(c)) {
      out.write(c);
    }
  }
  return out.toString();
}

/// Compare [other] à [own] mot à mot et classe chaque mot de [other]
/// (découpé aux espaces). Un signe isolé (pause) suit le mot d'avant.
///
/// Alignement local : on cherche la partie qui se ressemble le plus, sans
/// se laisser tromper par un petit mot commun loin de là. Trois mots au
/// plus entre cette partie et le bord du passage comptent comme différents :
/// c'est souvent là que deux versets se distinguent. Au-delà, seul le mot
/// qui touche cette partie est marqué, si [own] continue aussi.
List<WordMatch> compareWords(String own, String other) {
  final a = [
    for (final w in own.split(' '))
      if (_wordKey(w) case final k when k.isNotEmpty) k,
  ];
  final words = other.split(' ');
  final b = <String>[];
  final position = <int>[];
  for (var i = 0; i < words.length; i++) {
    final k = _wordKey(words[i]);
    if (k.isEmpty) continue;
    b.add(k);
    position.add(i);
  }

  const match = 3, miss = -1;
  final score = [
    for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0),
  ];
  var bi = 0, bj = 0;
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final diagonal =
          score[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? match : miss);
      var s = diagonal > 0 ? diagonal : 0;
      if (score[i - 1][j] + miss > s) s = score[i - 1][j] + miss;
      if (score[i][j - 1] + miss > s) s = score[i][j - 1] + miss;
      score[i][j] = s;
      if (s > score[bi][bj]) (bi, bj) = (i, j);
    }
  }

  final kinds = List.filled(b.length, WordMatch.outside);
  if (score[bi][bj] > 0) {
    var i = bi, j = bj;
    while (score[i][j] > 0) {
      final same = a[i - 1] == b[j - 1];
      if (score[i][j] == score[i - 1][j - 1] + (same ? match : miss)) {
        kinds[j - 1] = same ? WordMatch.same : WordMatch.different;
        i--;
        j--;
      } else if (score[i][j] == score[i][j - 1] + miss) {
        kinds[j - 1] = WordMatch.different;
        j--;
      } else {
        i--;
      }
    }
    if (j <= 3) {
      kinds.fillRange(0, j, WordMatch.different);
    } else if (i > 0) {
      kinds[j - 1] = WordMatch.different;
    }
    if (b.length - bj <= 3) {
      kinds.fillRange(bj, b.length, WordMatch.different);
    } else if (bi < a.length) {
      kinds[bj] = WordMatch.different;
    }
  }

  final result = List.filled(words.length, WordMatch.outside);
  for (var k = 0; k < b.length; k++) {
    final end = k + 1 < b.length ? position[k + 1] : words.length;
    result.fillRange(k == 0 ? 0 : position[k], end, kinds[k]);
  }
  return result;
}
