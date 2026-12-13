import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/ai_tasmi3.dart';
import 'package:imtidad/src/audio/tasmi3.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:recite_quran/recite_quran.dart' as rq;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('les données publiées ont la taille et l\'empreinte attendues', () {
    final f = File('tool/tasmi3_model/ordered_quran_phonemes.json.gz');
    expect(f.lengthSync(), AiTasmi3Model.phonemesFile.size);
    expect(
      sha256.convert(f.readAsBytesSync()).toString(),
      AiTasmi3Model.phonemesFile.sha256,
    );
  });

  test(
    'tasmi3 IA : chaque verset Hafs a le même nombre de mots, sauf 15:7',
    () async {
      final text = await QuranRepository().load(Riwaya.hafs);
      final repo = rq.QuranRepository(
        rq.QuranMetadataService(
          loader: () async => utf8.decode(
            gzip.decode(
              File('tool/tasmi3_model/ordered_quran_phonemes.json.gz')
                  .readAsBytesSync(),
            ),
          ),
        ),
      );
      final refused = <String>[];
      for (final sura in text.suras) {
        await repo.loadSurahAsync(sura.number);
        for (final v in sura.verses) {
          final map = AiWordMap.build(
            verses: [v],
            engineStart: (a) => repo.getAyahStartGlobalIndex(sura.number, a),
            engineCount: (a) =>
                repo.getVerse(sura.number, a)?.phonemeWords.length ?? -1,
          );
          if (map == null) refused.add('${sura.number}:${v.number}');
        }
      }
      expect(refused, ['15:7']);

      // Passage Al-Mulk 67:1-3 : mots du moteur → mots du passage.
      final mulk = text.suras[66];
      final verses = mulk.verses.sublist(0, 3);
      final map = AiWordMap.build(
        verses: verses,
        engineStart: (a) => repo.getAyahStartGlobalIndex(67, a),
        engineCount: (a) => repo.getVerse(67, a)?.phonemeWords.length ?? -1,
      )!;
      expect(map.startWord, 0);
      expect(map.toPassage(0), 0);
      final n1 = verses[0].text.split(' ').length;
      expect(map.toPassage(n1), n1);
      final total = verses.fold(0, (n, v) => n + v.text.split(' ').length);
      expect(map.toPassage(total), isNull);

      // Passage qui commence au verset 2 : le 1er mot du verset 2 = mot 0.
      final from2 = AiWordMap.build(
        verses: mulk.verses.sublist(1, 3),
        engineStart: (a) => repo.getAyahStartGlobalIndex(67, a),
        engineCount: (a) => repo.getVerse(67, a)?.phonemeWords.length ?? -1,
      )!;
      expect(from2.startWord, n1);
      expect(from2.toPassage(n1), 0);
      expect(from2.toPassage(0), isNull);
      // Et dans l'autre sens, pour reprendre après une faute.
      for (final k in [0, 1, n1 - 1, n1, total - 1]) {
        expect(map.toPassage(map.toEngine(k)), k);
      }
      expect(from2.toEngine(0), n1);

      // Deux sourates : refusé (ancien mode).
      expect(
        AiWordMap.build(
          verses: [text.suras[112].verses.last, text.suras[113].verses.first],
          engineStart: (_) => 0,
          engineCount: (_) => 0,
        ),
        isNull,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('suivi : mots reconnus et sautés venant du moteur', () {
    final t = Tasmi3Tracker(['قل', 'هو', 'الله', 'أحد']);
    t.heard(0);
    expect(t.cursor, 1);
    t.missed(1);
    t.heard(2);
    expect(t.cursor, 3);
    expect(t.errors, {1});
    expect(t.skipped, {1});
    t.heard(3);
    expect(t.done, isTrue);
    expect(t.correct, 3);
    // Hors limites : ignoré.
    t.heard(9);
    t.missed(-1);
    expect(t.errors, {1});
  });
}
