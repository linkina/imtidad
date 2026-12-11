import 'package:flutter_test/flutter_test.dart';

import 'package:imtidad/src/quran/text_tools.dart';

import 'test_support.dart';

/// La basmala de début de sourate vient du document officiel : c'est le
/// paragraphe qui suit le titre. On vérifie qu'elle est là partout où elle
/// doit l'être, sans jamais taper son texte.
void main() {
  test('Warsh : basmala avant chaque sourate sauf At-Tawba', () {
    final t = loadQuran(warshDocx);
    final basmalas = <String>{};
    for (final s in t.suras) {
      if (s.number == 9) {
        expect(s.headers, hasLength(1), reason: 'At-Tawba : titre seul');
      } else {
        expect(s.headers, hasLength(2), reason: 'sourate ${s.number}');
        basmalas.add(searchKey(s.headers[1]));
      }
    }
    // Mêmes lettres partout (le document varie parfois sur un signe).
    expect(basmalas, hasLength(1));
  });

  test('Hafs : basmala avant chaque sourate sauf Al-Fatiha et At-Tawba', () {
    final t = loadQuran(hafsDocx);
    final basmalas = <String>{};
    for (final s in t.suras) {
      if (s.number == 1 || s.number == 9) {
        // Al-Fatiha : la basmala est son premier verset.
        expect(s.headers, hasLength(1), reason: 'sourate ${s.number}');
      } else {
        expect(s.headers, hasLength(2), reason: 'sourate ${s.number}');
        basmalas.add(searchKey(s.headers[1]));
      }
    }
    expect(basmalas, hasLength(1));
  });
}
