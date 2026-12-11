import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  for (final path in [hafsDocx, warshDocx]) {
    test('pages du mushaf : $path', () {
      final text = loadQuran(path);
      expect(text.pageCount, 604);
      final again = [
        for (var p = 1; p <= text.pageCount; p++) ...text.versesOnPage(p),
      ];
      // Les pages, mises bout à bout, redonnent tous les versets dans l'ordre.
      expect(again, text.allVerses);
      for (var p = 1; p <= text.pageCount; p++) {
        expect(text.versesOnPage(p), isNotEmpty, reason: 'page $p');
        expect(text.allVerses[text.firstIndexOnPage(p)].page, p);
      }
      final last = text.suras.last;
      expect(
        text.allVerses[text.indexOf(last.number, last.verses.length)],
        same(last.verses.last),
      );
    });
  }
}
