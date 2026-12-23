import '../quran/text_tools.dart';

/// Mots d'un verset reconnus dans ce que la reconnaissance vocale a
/// entendu. On compare les lettres de base (sans voyelles ni alif), dans
/// l'ordre, avec la plus longue suite commune.
List<bool> matchWords(List<String> expected, List<String> heard) {
  final a = [for (final w in expected) searchKey(w)];
  final b = [for (final w in heard) searchKey(w)];
  final n = a.length, m = b.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i].isNotEmpty && a[i] == b[j]
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final out = List<bool>.filled(n, false);
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (a[i].isNotEmpty && a[i] == b[j]) {
      out[i] = true;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return out;
}

/// Distance d'édition entre deux mots (lettres de base).
int _distance(String a, String b) {
  if (a == b) return 0;
  var prev = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Deux mots (déjà réduits par [searchKey]) se ressemblent assez : la
/// reconnaissance vocale écrit souvent un mot du mushaf avec une
/// orthographe courante (une lettre de plus ou de moins).
bool sameWord(String expected, String heard) {
  if (expected.isEmpty || heard.isEmpty) return false;
  if (expected == heard) return true;
  final len = expected.length > heard.length ? expected.length : heard.length;
  if (len < 3) return false;
  return _distance(expected, heard) <= (len <= 5 ? 1 : 2);
}

/// Suivi d'un tasmi3 en direct : on avance mot par mot dans le texte
/// officiel au rythme de ce que la reconnaissance vocale entend. Le texte
/// affiché reste toujours celui du mushaf : ce que la reconnaissance écrit
/// ne sert qu'à comparer.
class Tasmi3Tracker {
  /// [allowedBefore] : mots qu'on peut dire juste avant le mot d'index
  /// donné sans faute (la basmala au début d'une nouvelle sourate).
  Tasmi3Tracker(
    List<String> expectedWords, {
    Map<int, List<String>> allowedBefore = const {},
    Set<int> passageStarts = const {},
  }) : _starts = passageStarts,
       _keys = [for (final w in expectedWords) searchKey(w)],
       _allowed = {
         for (final e in allowedBefore.entries)
           e.key: [
             for (final w in e.value)
               if (searchKey(w).isNotEmpty) searchKey(w),
           ],
       },
       retry = {},
       revealed = {},
       errors = {},
       skipped = {},
       hints = {};

  Tasmi3Tracker._copy(Tasmi3Tracker o)
    : _starts = o._starts,
      _keys = o._keys,
      _allowed = o._allowed,
      cursor = o.cursor,
      started = o.started,
      retry = {...o.retry},
      revealed = {...o.revealed},
      errors = {...o.errors},
      skipped = {...o.skipped},
      hints = {...o.hints};

  final List<String> _keys;
  final Map<int, List<String>> _allowed;

  /// Premiers mots d'un passage qui ne suit pas le précédent (révision) :
  /// comme au tout début, ce qui est dit avant de le reconnaître est ignoré.
  final Set<int> _starts;

  /// On juge les mots entendus : un premier mot du passage a été reconnu.
  bool get _judging => started && !_starts.contains(cursor);

  /// Mots en faute qu'on attend de nouveau : bien redits, ils ne comptent
  /// plus comme faux.
  final Set<int> retry;

  /// Mots en faute déjà montrés à l'élève : redits ensuite, ils comptent
  /// comme aidés.
  final Set<int> revealed;

  /// Prochain mot attendu (les mots avant lui sont récités).
  int cursor = 0;

  /// Un premier mot a été reconnu : avant, on ignore ce qui est dit
  /// (isti'adha, basmala).
  bool started = false;

  /// Mots faux ou sautés.
  final Set<int> errors;

  /// Mots sautés (jamais dits) : ils restent cachés pendant le tasmi3.
  final Set<int> skipped;

  /// Mots montrés en aide (« Mot suivant »).
  final Set<int> hints;

  int get length => _keys.length;
  bool get done => cursor >= _keys.length;

  Tasmi3Tracker copy() => Tasmi3Tracker._copy(this);

  /// Un mot vide (signe seul) est sauté sans compter d'erreur.
  void _skipEmpty() {
    while (cursor < _keys.length && _keys[cursor].isEmpty) {
      cursor++;
    }
  }

  /// Traite les mots entendus, dans l'ordre.
  void feed(Iterable<String> heardWords) {
    final heard = [
      for (final w in heardWords)
        if (searchKey(w).isNotEmpty) searchKey(w),
    ];
    var j = 0;
    while (j < heard.length) {
      _skipEmpty();
      if (done) return;
      final h = heard[j];
      retry.removeWhere((k) => cursor - k > retryWindow);
      // Un mot en faute, redit correctement.
      final again = (retry.toList()..sort())
          .where((k) => sameWord(_keys[k], h))
          .firstOrNull;
      if (again != null) {
        corrected(again);
        j++;
        continue;
      }
      // Le mot attendu.
      if (sameWord(_keys[cursor], h)) {
        started = true;
        cursor++;
        j++;
        continue;
      }
      // Un mot du mushaf coupé en deux par la reconnaissance.
      if (j + 1 < heard.length &&
          sameWord(_keys[cursor], '$h${heard[j + 1]}')) {
        started = true;
        cursor++;
        j += 2;
        continue;
      }
      // Au début d'une nouvelle sourate : la basmala n'est pas une faute.
      if (_allowed[cursor]?.any((a) => sameWord(a, h)) ?? false) {
        j++;
        continue;
      }
      // Deux mots du mushaf collés par la reconnaissance.
      if (cursor + 1 < _keys.length &&
          sameWord('${_keys[cursor]}${_keys[cursor + 1]}', h)) {
        started = true;
        cursor += 2;
        j++;
        continue;
      }
      // Un ou deux mots sautés.
      var jumped = false;
      for (var k = 1; k <= 2 && cursor + k < _keys.length; k++) {
        if (sameWord(_keys[cursor + k], h)) {
          if (_judging) {
            for (var x = cursor; x < cursor + k; x++) {
              if (_keys[x].isNotEmpty) {
                errors.add(x);
                skipped.add(x);
              }
            }
          }
          started = true;
          cursor += k + 1;
          j++;
          jumped = true;
          break;
        }
      }
      if (jumped) continue;
      // L'élève reprend quelques mots en arrière (après une faute, ou pour
      // retrouver le fil) : ce n'est pas une faute.
      if (started && _recent(h)) {
        j++;
        continue;
      }
      // Mot faux : l'erreur reste sur le mot attendu, qui n'est pas
      // dévoilé. Avant le premier mot reconnu, on ignore.
      // Pendant une correction, un essai raté ne fait pas une faute de plus.
      if (_judging && retry.difference(revealed).isEmpty) errors.add(cursor);
      j++;
    }
    _skipEmpty();
  }

  /// Tasmi3 IA : le mot [k] a été reconnu par le moteur, parfois après
  /// avoir été signalé faux.
  void heard(int k) {
    if (k < 0 || k >= length) return;
    started = true;
    if (errors.contains(k)) return corrected(k);
    skipped.remove(k);
    if (k + 1 > cursor) cursor = k + 1;
    _skipEmpty();
  }

  /// Tasmi3 IA : le mot [k] a été sauté (le moteur a reconnu un mot plus
  /// loin). Il reste caché pendant le tasmi3.
  void missed(int k) {
    if (k < 0 || k >= length) return;
    started = true;
    if (_keys[k].isNotEmpty) {
      errors.add(k);
      skipped.add(k);
    }
    if (k + 1 > cursor) cursor = k + 1;
    _skipEmpty();
  }

  /// Nombre de mots récités après une faute pendant lesquels on accepte
  /// encore sa correction.
  static const retryWindow = 5;

  /// Le mot en faute [k] vient d'être redit correctement : il n'est plus
  /// faux (seulement aidé s'il avait déjà été montré).
  void corrected(int k) {
    if (k < 0 || k >= length) return;
    errors.remove(k);
    skipped.remove(k);
    retry.remove(k);
    if (revealed.contains(k)) hints.add(k);
    if (k + 1 > cursor) cursor = k + 1;
    _skipEmpty();
  }

  /// Le mot entendu est l'un des derniers mots déjà récités.
  bool _recent(String h) {
    final from = cursor - recentWindow < 0 ? 0 : cursor - recentWindow;
    for (var i = cursor - 1; i >= from; i--) {
      if (sameWord(_keys[i], h)) return true;
    }
    return false;
  }

  /// Nombre de mots en arrière qu'on peut redire sans faute.
  static const recentWindow = 8;

  /// Après une faute : les mots [ks] sont montrés (en rouge, ils restent
  /// comptés comme fautes) et l'écoute reprend au mot qui suit.
  void reveal(Iterable<int> ks) {
    for (final k in ks) {
      if (k < 0 || k >= length) continue;
      skipped.remove(k);
      revealed.add(k);
      if (_keys[k].isNotEmpty) errors.add(k);
      if (k + 1 > cursor) cursor = k + 1;
    }
    _skipEmpty();
  }

  /// Aide : le mot attendu est montré (compté comme aidé).
  void hint() {
    if (!done) hints.add(cursor);
  }

  /// Mots récités sans erreur ni aide.
  int get correct => [
    for (var i = 0; i < cursor; i++)
      if (!errors.contains(i) && !hints.contains(i)) i,
  ].length;
}
