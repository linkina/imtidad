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
  Tasmi3Tracker(List<String> expectedWords)
    : _keys = [for (final w in expectedWords) searchKey(w)],
      errors = {},
      skipped = {},
      hints = {};

  Tasmi3Tracker._copy(Tasmi3Tracker o)
    : _keys = o._keys,
      cursor = o.cursor,
      started = o.started,
      errors = {...o.errors},
      skipped = {...o.skipped},
      hints = {...o.hints};

  final List<String> _keys;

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
          if (started) {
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
      if (started) errors.add(cursor);
      j++;
    }
    _skipEmpty();
  }

  /// Tasmi3 IA : le mot [k] a été reconnu par le moteur.
  void heard(int k) {
    if (k < 0 || k >= length) return;
    started = true;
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
      if (_keys[k].isNotEmpty) errors.add(k);
      if (k + 1 > cursor) cursor = k + 1;
    }
    _skipEmpty();
  }

  /// Mode sans IA : compare un morceau de récitation (ce que la
  /// reconnaissance a écrit jusqu'à une pause) au texte, à partir du mot
  /// attendu. Les mots retrouvés sont justes ; les mots du texte passés
  /// entre deux mots retrouvés sont faux ou oubliés. Ce qui suit le
  /// dernier mot retrouvé n'est pas encore jugé. Les mots entendus en trop
  /// (isti'adha, reprise de quelques mots) sont ignorés. Rend les
  /// nouvelles fautes.
  Set<int> judge(List<String> heardWords) {
    _skipEmpty();
    final heard = [
      for (final w in heardWords)
        if (searchKey(w).isNotEmpty) searchKey(w),
    ];
    if (done || heard.isEmpty) return const {};
    final start = cursor;
    final n = (_keys.length - start).clamp(0, heard.length + judgeAhead);
    final m = heard.length;
    const none = -1 << 30;
    // score[i][j] : meilleur score après i mots du texte et j mots entendus.
    final score = List.generate(n + 1, (_) => List<int>.filled(m + 1, none));
    final from = List.generate(n + 1, (_) => List<int>.filled(m + 1, -1));
    final matched = List.generate(
      n + 1,
      (_) => List<bool>.filled(m + 1, false),
    );
    for (var j = 0; j <= m; j++) {
      score[0][j] = 0;
    }
    var bestScore = 0, bestI = 0, bestJ = 0;
    void relax(int i, int j, int ni, int nj, int gain, bool isMatch) {
      final v = score[i][j] + gain;
      if (v > score[ni][nj]) {
        score[ni][nj] = v;
        from[ni][nj] = i * (m + 1) + j;
        matched[ni][nj] = isMatch;
      }
    }

    for (var i = 0; i <= n; i++) {
      for (var j = 0; j <= m; j++) {
        if (score[i][j] == none) continue;
        if (matched[i][j] && score[i][j] > bestScore) {
          bestScore = score[i][j];
          bestI = i;
          bestJ = j;
        }
        final k = start + i;
        // Mot entendu en trop.
        if (j < m) relax(i, j, i, j + 1, 0, false);
        if (i < n) {
          // Mot du texte oublié ou dit faux.
          relax(i, j, i + 1, j, _keys[k].isEmpty ? 0 : -1, false);
          if (j < m && sameWord(_keys[k], heard[j])) {
            relax(i, j, i + 1, j + 1, 2, true);
          }
          // Un mot du texte coupé en deux par la reconnaissance.
          if (j + 1 < m && sameWord(_keys[k], '${heard[j]}${heard[j + 1]}')) {
            relax(i, j, i + 1, j + 2, 2, true);
          }
          // Deux mots du texte collés par la reconnaissance.
          if (j < m &&
              i + 1 < n &&
              sameWord('${_keys[k]}${_keys[k + 1]}', heard[j])) {
            relax(i, j, i + 2, j + 1, 4, true);
          }
        }
      }
    }
    if (bestI == 0) return const {};
    // On remonte le chemin : les mots du texte sans mot entendu sont fautes.
    final ok = <int>{};
    var i = bestI, j = bestJ;
    while (i > 0) {
      final p = from[i][j];
      final pi = p ~/ (m + 1), pj = p % (m + 1);
      if (matched[i][j]) {
        for (var x = pi; x < i; x++) {
          ok.add(start + x);
        }
      }
      i = pi;
      j = pj;
    }
    final fresh = <int>{};
    for (var x = start; x < start + bestI; x++) {
      if (ok.contains(x) || _keys[x].isEmpty) continue;
      if (errors.add(x)) fresh.add(x);
    }
    started = true;
    cursor = start + bestI;
    _skipEmpty();
    return fresh;
  }

  /// Mots du texte qu'on peut sauter d'un coup dans un morceau.
  static const judgeAhead = 8;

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
