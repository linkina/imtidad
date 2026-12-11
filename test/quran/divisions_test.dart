import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/divisions.dart';

import 'test_support.dart';

void main() {
  final hafs = loadQuran(hafsDocx);
  final divisions = QuranDivisions.fromTanzilXml(
    File(QuranDivisions.tanzilMetadataAsset).readAsStringSync(),
    hafs,
  );

  test('Hafs : 30 juz\' et 240 quarts de hizb, dans l\'ordre', () {
    expect(divisions.juzStarts, hasLength(30));
    expect(divisions.quarterStarts, hasLength(240));
    for (var i = 1; i < 240; i++) {
      expect(
        divisions.quarterStarts[i],
        greaterThan(divisions.quarterStarts[i - 1]),
      );
    }
    // Chaque juz' commence au début d'un hizb (tous les 8 quarts).
    for (var j = 0; j < 30; j++) {
      expect(divisions.juzStarts[j], divisions.quarterStarts[j * 8]);
    }
  });

  test('Hafs : quarts = signes ۞ officiels + débuts de sourate', () {
    final marked = <int>{
      for (var i = 0; i < hafs.allVerses.length; i++)
        if (hafs.allVerses[i].text.contains('۞')) i,
    };
    expect(marked, hasLength(199));
    final starts = divisions.quarterStarts.toSet();
    // Tout signe officiel ouvre un quart…
    expect(marked.difference(starts), isEmpty);
    // … et Tanzil est d'accord partout sauf en 15:49 (Tanzil : 15:50).
    final tanzil = RegExp(r'<quarter index="\d+" sura="(\d+)" aya="(\d+)"')
        .allMatches(File(QuranDivisions.tanzilMetadataAsset).readAsStringSync())
        .map((m) => hafs.indexOf(int.parse(m[1]!), int.parse(m[2]!)))
        .toSet();
    expect(starts.difference(tanzil), {hafs.indexOf(15, 49)});
    // Les juz' Tanzil sont identiques.
    final tanzilJuz = RegExp(r'<juz index="\d+" sura="(\d+)" aya="(\d+)"')
        .allMatches(File(QuranDivisions.tanzilMetadataAsset).readAsStringSync())
        .map((m) => hafs.indexOf(int.parse(m[1]!), int.parse(m[2]!)))
        .toList();
    expect(divisions.juzStarts, tanzilJuz);
    // … et tout quart sans signe commence une sourate.
    for (final i in starts.difference(marked)) {
      expect(hafs.allVerses[i].number, 1, reason: 'quart $i');
    }
  });

  test('Hafs : juz\', hizb et quart d\'un verset', () {
    final first = divisions.juzStarts[1];
    expect(divisions.juzOf(first), 2);
    expect(divisions.juzOf(first - 1), 1);
    expect(divisions.hizbOf(first), 3);
    expect(divisions.quarterOf(hafs.allVerses.length - 1), 240);
    expect(divisions.hizbStarts, hasLength(60));
  });
}
