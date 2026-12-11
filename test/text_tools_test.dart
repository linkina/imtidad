import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/text_tools.dart';
import 'package:imtidad/src/reader/search_screen.dart';

import 'quran/test_support.dart';

/// Sans les marques de direction ni l'espace insécable.
String plain(String s) => s.replaceAll('\u200E', '').replaceAll('\u00A0', ' ');

void main() {
  // Aucun texte coranique n'est tapé ici : les mots cherchés sont pris
  // dans le texte officiel lui-même.
  for (final path in [hafsDocx, warshDocx]) {
    test('recherche dans le texte officiel : $path', () {
      final text = loadQuran(path);
      final keys = [for (final v in text.allVerses) searchKey(v.text)];
      for (final index in [0, 300, 2000, 4000, text.allVerses.length - 1]) {
        final words = keys[index].split(' ');
        final query = words.length > 1 ? '${words[0]} ${words[1]}' : words[0];
        final results = searchVerses(keys, query, limit: 100000);
        expect(results, contains(index), reason: 'verset $index');
      }
      // La clé ne garde que des lettres et des espaces simples.
      for (final k in keys) {
        expect(k.contains('  '), isFalse);
        expect(k.trim(), k);
      }
    });
  }

  test('les voyelles sont ignorées par la recherche', () {
    final text = loadQuran(hafsDocx);
    final verse = text.allVerses[10].text;
    final noMarks = String.fromCharCodes(
      verse.runes.where((r) => !(r >= 0x064B && r <= 0x065F) && r != 0x0670),
    );
    expect(searchKey(noMarks), searchKey(verse));
    expect(letterCount(verse), letterCount(noMarks));
    expect(letterCount(verse), greaterThan(0));
  });

  test('nombres courts : k pour mille, M pour million', () {
    expect(plain(compactCount(950)), '950');
    expect(plain(compactCount(1000)), '1 k');
    expect(plain(compactCount(12340)), '12,3 k');
    expect(plain(compactCount(12340, 'en')), '12.3 k');
    expect(plain(compactCount(250000)), '250 k');
    expect(plain(compactCount(1250000)), '1,25 M');
    expect(plain(compactCount(320000000)), '320 M');
    // Le suffixe reste à droite du nombre, même en arabe.
    expect(compactCount(12340), startsWith('\u200E'));
    expect(compactCount(12340), endsWith('k\u200E'));
  });
}
