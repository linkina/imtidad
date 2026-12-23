import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/ai_tasmi3.dart';
import 'package:imtidad/src/audio/tasmi3.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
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

  test(
    'tasmi3 IA sur deux sourates : une correspondance par sourate',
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
      await repo.loadSurahAsync(113);
      await repo.loadSurahAsync(114);
      AiWordMap? mapOf(List<Verse> part) {
        final sura = part.first.sura;
        return AiWordMap.build(
          verses: part,
          engineStart: (a) => repo.getAyahStartGlobalIndex(sura, a),
          engineCount: (a) => repo.getVerse(sura, a)?.phonemeWords.length ?? -1,
        );
      }

      // Fin d'Al-Falaq (113:4-5) puis toute An-Nas.
      final falaq = text.suras[112].verses.sublist(3);
      final nas = text.suras[113].verses;
      final plan = AiPassagePlan.build([...falaq, ...nas], mapOf)!;
      expect(plan.parts.map((m) => m.sura), [113, 114]);
      final n1 = falaq.fold(0, (n, v) => n + v.text.split(' ').length);
      expect(plan.offsets, [0, n1]);
      expect(plan.lastOf(0), n1 - 1);

      // Le 1er mot d'An-Nas pour le moteur (mot 0 de la sourate 114)
      // est le mot n1 du passage.
      expect(plan.toPassage(1, 0), n1);
      expect(plan.partOf(n1 - 1), 0);
      expect(plan.partOf(n1), 1);
      expect(plan.toEngine(n1), 0);
      // Dans Al-Falaq, le moteur compte depuis le début de la sourate.
      expect(plan.toPassage(0, plan.parts[0].startWord), 0);
      expect(plan.toEngine(0), plan.parts[0].startWord);

      // Une seule sourate : une seule partie.
      expect(AiPassagePlan.build(nas, mapOf)!.parts, hasLength(1));
      // Un verset refusé (15:7) refuse tout le passage.
      await repo.loadSurahAsync(15);
      expect(
        AiPassagePlan.build([
          ...text.suras[14].verses.sublist(5, 8),
          ...text.suras[15].verses.sublist(0, 2),
        ], mapOf),
        isNull,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('révision en Warsh : chaque passage garde ses propres mots', () async {
    final hafs = await QuranRepository().load(Riwaya.hafs);
    final warsh = await QuranRepository().load(Riwaya.warsh);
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
    await repo.loadSurahAsync(67);
    final mulk = warsh.suras[66].verses;
    AiWordMap? mapOf(List<Verse> part) => AiWordMap.across(
      passage: part,
      warshSura: mulk,
      hafsSura: hafs.suras[66].verses,
      engineStart: (a) => repo.getAyahStartGlobalIndex(67, a),
      engineCount: (a) => repo.getVerse(67, a)?.phonemeWords.length ?? -1,
    );
    final first = mulk.sublist(0, 2), second = mulk.sublist(19, 21);
    final plan = AiPassagePlan.build([...first, ...second], mapOf)!;
    expect(plan.parts, hasLength(2));
    // Les mêmes mots que si le second passage était récité seul.
    final alone = mapOf(second)!;
    final n = plan.offsets[1];
    expect(plan.parts[1].startWord, alone.startWord);
    expect(plan.toPassage(1, alone.startWord), n);
    expect(plan.toPassage(1, alone.endWord), n + alone.lastMapped);
    expect(plan.toPassage(0, alone.startWord), isNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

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

  test('alignement de deux textes presque identiques', () {
    // Mots ordinaires, pas un texte coranique.
    final a = ['كتاب', 'قلم', 'باب', 'شمس', 'قمر'];
    final b = ['بيت', 'كتاب', 'قلم', 'باب', 'شمس', 'قمر'];
    expect(alignWords(a, b), [1, 2, 3, 4, 5]);
    // Un mot écrit autrement reste à sa place.
    expect(alignWords(['كتاب', 'ورق', 'باب'], ['كتاب', 'نجم', 'باب']), [
      0,
      1,
      2,
    ]);
    // Un mot en plus d'un côté.
    expect(alignWords(['كتاب', 'نجم', 'قلم', 'باب'], ['كتاب', 'قلم', 'باب']), [
      0,
      null,
      1,
      2,
    ]);
  });

  test(
    'tasmi3 IA en Warsh : chaque sourate trouve ses mots chez le moteur Hafs',
    () async {
      final hafs = await QuranRepository().load(Riwaya.hafs);
      final warsh = await QuranRepository().load(Riwaya.warsh);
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
      final refused = <int>[];
      for (final ws in warsh.suras) {
        final n = ws.number;
        await repo.loadSurahAsync(n);
        final map = AiWordMap.across(
          passage: ws.verses,
          warshSura: ws.verses,
          hafsSura: hafs.suras[n - 1].verses,
          engineStart: (a) => repo.getAyahStartGlobalIndex(n, a),
          engineCount: (a) => repo.getVerse(n, a)?.phonemeWords.length ?? -1,
        );
        if (map == null) refused.add(n);
      }
      expect(refused, isEmpty);

      // Al-Fatiha : la basmala est un verset en Hafs, pas en Warsh. Le
      // premier mot Warsh suit donc le 5e mot du moteur.
      await repo.loadSurahAsync(1);
      final fatiha = AiWordMap.across(
        passage: warsh.suras[0].verses,
        warshSura: warsh.suras[0].verses,
        hafsSura: hafs.suras[0].verses,
        engineStart: (a) => repo.getAyahStartGlobalIndex(1, a),
        engineCount: (a) => repo.getVerse(1, a)?.phonemeWords.length ?? -1,
      )!;
      expect(fatiha.startWord, 4);
      expect(fatiha.toPassage(4), 0);
      expect(fatiha.toPassage(0), isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
