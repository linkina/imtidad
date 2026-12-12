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
