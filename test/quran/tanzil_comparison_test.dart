import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Comparaison du texte officiel Hafs (KFGQPC) avec le texte Uthmani de
/// Tanzil, source indépendante.
///
/// Les deux textes n'utilisent pas les mêmes codes Unicode pour les signes
/// (harakat, petits signes, marques de hizb...). La comparaison porte donc sur
/// les lettres de base de chaque verset, mot par mot. Cette normalisation sert
/// UNIQUEMENT à comparer : le texte affiché dans l'app n'est jamais modifié.
///
/// Les écarts trouvés sont listés dans
/// test/fixtures/tanzil_hafs_differences.json pour le relecteur. Rien n'est
/// corrigé automatiquement, et toute nouvelle différence fait échouer le test.

final _letter = RegExp(r'\p{Lo}', unicode: true);

/// Équivalences d'écriture entre les deux sources (décomposition Unicode des
/// lettres avec hamza ou madda, alif wasla, ya final sans points).
const _equivalents = {
  0x0622: 0x0627, // آ -> ا (madda à part)
  0x0623: 0x0627, // أ -> ا (hamza à part)
  0x0625: 0x0627, // إ -> ا
  0x0671: 0x0627, // ٱ -> ا
  0x0624: 0x0648, // ؤ -> و
  0x0626: 0x064A, // ئ -> ي
  0x0649: 0x064A, // ى -> ي (KFGQPC code le ya final avec U+064A)
};

String baseLetters(String verse) {
  final words = <String>[];
  for (final word in verse.split(RegExp(r'\s+'))) {
    final b = StringBuffer();
    for (final rune in word.runes) {
      final c = String.fromCharCode(rune);
      if (!_letter.hasMatch(c)) continue;
      b.writeCharCode(_equivalents[rune] ?? rune);
    }
    if (b.isNotEmpty) words.add(b.toString());
  }
  return words.join(' ');
}

Map<String, String> readTanzil() {
  final result = <String, String>{};
  final lines = File('test/fixtures/tanzil/quran-uthmani.txt')
      .readAsLinesSync();
  for (final line in lines) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final parts = line.split('|');
    result['${parts[0]}:${parts[1]}'] = parts.sublist(2).join('|');
  }
  return result;
}

void main() {
  test('Hafs : le texte officiel correspond à Tanzil (écarts revus)', () {
    final hafs = loadQuran(hafsDocx);
    final tanzil = readTanzil();
    expect(tanzil.length, 6236);

    final differences = <String>[];
    for (final sura in hafs.suras) {
      // Tanzil place la basmala au début du verset 1 ; le document officiel
      // l'écrit à part (2e paragraphe d'en-tête). On la retire côté Tanzil.
      final basmala = sura.headers.length == 2
          ? baseLetters(sura.headers[1])
          : null;
      for (final verse in sura.verses) {
        final ref = '${sura.number}:${verse.number}';
        var expected = baseLetters(tanzil[ref]!);
        if (verse.number == 1 && basmala != null) {
          expect(expected.startsWith('$basmala '), isTrue, reason: ref);
          expected = expected.substring(basmala.length + 1);
        }
        if (baseLetters(verse.text) != expected) differences.add(ref);
      }
    }

    // Rapport pour le relecteur.
    final report = File('build/reports/tanzil-hafs-differences.json');
    report.parent.createSync(recursive: true);
    report.writeAsStringSync(jsonEncode(differences));

    final reviewed =
        (readJson('test/fixtures/tanzil_hafs_differences.json')['differences']
                as List)
            .map((d) => d['ref'] as String)
            .toList();
    expect(
      differences,
      reviewed,
      reason: 'Écarts avec Tanzil différents de la liste revue',
    );
  });
}
