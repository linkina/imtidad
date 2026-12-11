import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';

import 'test_support.dart';

/// Nombre de versets par sourate (dans les deux riwayas) d'après Tanzil,
/// source indépendante, pour Hafs (numérotation koufie).
List<int> tanzilHafsCounts() {
  final xml = String.fromCharCodes(
    readBytes('test/fixtures/tanzil/quran-data.xml'),
  );
  final suras = RegExp(r'<sura index="(\d+)" ayas="(\d+)"').allMatches(xml);
  return [for (final m in suras) int.parse(m.group(2)!)];
}

void main() {
  group('Hafs', () {
    late QuranText hafs;
    setUpAll(() => hafs = loadQuran(hafsDocx));

    test('114 sourates et 6236 versets', () {
      expect(hafs.suras.length, 114);
      expect(hafs.verseCount, 6236);
    });

    test('versets par sourate identiques à Tanzil', () {
      final expected = tanzilHafsCounts();
      expect(expected.length, 114);
      expect([for (final s in hafs.suras) s.verses.length], expected);
    });
  });

  group('Warsh', () {
    late QuranText warsh;
    setUpAll(() => warsh = loadQuran(warshDocx));

    test('114 sourates et 6214 versets', () {
      expect(warsh.suras.length, 114);
      expect(warsh.verseCount, 6214);
    });

    test('versets par sourate identiques à la référence', () {
      final ref = readJson('test/fixtures/warsh_verse_counts.json');
      final expected = (ref['counts'] as List).cast<int>();
      expect(expected.length, 114);
      expect(ref['total'], 6214);
      expect([for (final s in warsh.suras) s.verses.length], expected);
    });
  });

  for (final (name, path) in [('Hafs', hafsDocx), ('Warsh', warshDocx)]) {
    test('$name : numérotation continue et pages du mushaf', () {
      final q = loadQuran(path);
      var lastPage = 1;
      for (final s in q.suras) {
        expect(
          s.headers,
          isNotEmpty,
          reason: 'titre de la sourate ${s.number}',
        );
        for (var i = 0; i < s.verses.length; i++) {
          final v = s.verses[i];
          expect(v.number, i + 1);
          expect(v.sura, s.number);
          expect(v.text.trim(), isNotEmpty);
          expect(v.page, greaterThanOrEqualTo(lastPage));
          lastPage = v.page;
        }
      }
      expect(q.suras.first.verses.first.page, 1);
      expect(q.suras.last.verses.last.page, 604);
    });
  }
}
