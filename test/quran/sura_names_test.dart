import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/sura_names.dart';

void main() {
  test('les 114 noms de sourates viennent des métadonnées Tanzil', () {
    final xml = File('assets/quran/tanzil/quran-data.xml').readAsStringSync();
    final names = SuraNames.parse(xml);
    expect(names, hasLength(114));
    expect(names.toSet(), hasLength(114));
    expect(names.every((n) => n.isNotEmpty), isTrue);
  });
}
