import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

import 'test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('l\'app charge les fichiers officiels depuis ses assets', () async {
    final repo = QuranRepository();
    for (final riwaya in Riwaya.values) {
      final text = await repo.load(riwaya);
      expect(text.verseCount, riwaya.expectedVerses);
    }
  });

  test('chaque verset est restitué à l\'identique du document officiel', () {
    // Recoller titres, versets et marqueurs redonne exactement le texte du
    // document (le lecteur le vérifie aussi paragraphe par paragraphe).
    for (final path in [hafsDocx, warshDocx]) {
      final xml = KfgqpcDocument.documentXml(readBytes(path));
      final allText = RegExp(r'<w:t(?: [^>]*)?>([^<]*)</w:t>')
          .allMatches(xml)
          .map((m) => m.group(1))
          .join();
      final q = loadQuran(path);
      final rebuilt = StringBuffer();
      for (final s in q.suras) {
        s.headers.forEach(rebuilt.write);
        for (var i = 0; i < s.verses.length; i++) {
          rebuilt
            ..write(s.verses[i].text)
            ..write(s.verses[i].endMarker);
        }
      }
      // Seules les espaces entre versets d'un même paragraphe sont absentes
      // de la reconstruction : on les retire des deux côtés pour comparer.
      String strip(String t) => t.replaceAll(' ', '');
      expect(strip(rebuilt.toString()), strip(allText), reason: path);
    }
  });
}
