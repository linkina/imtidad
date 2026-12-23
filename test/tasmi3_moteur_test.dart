import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recite_quran/recite_quran.dart' as rq;

/// Le moteur de suivi, nourri avec les phonèmes de référence (fichier de
/// données publié) à la place du micro, comme s'ils arrivaient peu à peu.
class _Voice {
  _Voice(this.words, {int start = 0, int? end}) {
    follow(start, end);
  }

  /// Comme l'app au début de chaque partie : nouvelle plage, texte vidé.
  void follow(int start, int? end) {
    _text = '';
    final bounds = [0];
    for (final w in words) {
      bounds.add(bounds.last + w.length);
    }
    seq.setSurahReference(
      rq.SetSurahReferenceCommand(
        fullPhonemes: words.join(),
        boundaries: bounds,
        surahNumber: 9,
        startGlobalWord: start,
        endGlobalWord: end,
        forceClear: true,
      ),
    );
  }

  final List<String> words;
  String _text = '';

  /// Derniers états reçus : faux (true) ou juste (false).
  final red = <int, bool>{};

  /// Mots signalés faux à un moment ou à un autre.
  final flagged = <int>{};

  late final seq = rq.DictationSequencer((e) {
    if (e['event'] != 'highlight') return;
    final w = e['word_id'] as int;
    red[w] = e['is_red'] as bool;
    if (red[w]!) flagged.add(w);
  });

  void sound(String phonemes) {
    for (var i = 0; i < phonemes.length; i += 4) {
      final to = i + 4 > phonemes.length ? phonemes.length : i + 4;
      _text += phonemes.substring(i, to);
      seq.syncStream(
        rq.SyncStreamCommand(
          asrText: _text,
          timestamps: List.filled(_text.length, 0),
        ),
      );
    }
  }

  void say(int from, int to) => sound(words.sublist(from, to).join());

  Set<int> get green => {
    for (final e in red.entries)
      if (!e.value) e.key,
  };
}

Set<int> _range(int a, int b) => {for (var i = a; i < b; i++) i};

void main() {
  late List<String> tawba, mulk;
  late String istiadha;

  setUpAll(() async {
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
    await repo.loadSurahAsync(9);
    await repo.loadSurahAsync(16);
    await repo.loadSurahAsync(67);
    tawba = [for (final w in repo.getSurahWords(9)) w.phoneme];
    mulk = [for (final w in repo.getSurahWords(67)) w.phoneme];
    // « … billahi mina ach-chaytani ar-rajim » : la fin de 16:98.
    final nahl = repo.getVerse(16, 98)!.phonemeWords;
    istiadha = nahl.sublist(nahl.length - 4).join();
  });

  // At-Tawba 9:2, la séance filmée : « … Allahi wa anna Allaha moukhzi ».
  const wa = 19; // « wa anna »

  test('récitation juste : aucun mot faux', () {
    final v = _Voice(tawba)..say(0, 40);
    expect(v.flagged, isEmpty);
    expect(v.green, containsAll(_range(0, 39)));
  });

  test("l'isti'adha avant le premier mot ne le rend pas faux", () {
    final v = _Voice(tawba)
      ..sound(istiadha)
      ..say(0, 12);
    expect(v.flagged, isEmpty);
    expect(v.green, containsAll(_range(0, 11)));
  });

  test('reprendre quelques mots en arrière ne rend pas faux le suivant', () {
    for (var back = 1; back <= 6; back++) {
      final v = _Voice(tawba)
        ..say(0, wa)
        ..say(wa - back, wa + 8);
      expect(v.flagged, isEmpty, reason: 'reprise de $back mots');
      expect(v.green, containsAll(_range(0, wa + 7)));
    }
  });

  test('reprises partout dans Al-Mulk : aucun mot faux', () {
    final failed = <String>[];
    for (var at = 1; at < 90; at++) {
      for (var back = 1; back <= 5 && back <= at; back++) {
        final v = _Voice(mulk)
          ..say(0, at)
          ..say(at - back, at + 8);
        if (v.flagged.isNotEmpty) failed.add('$at-$back : ${v.flagged}');
      }
    }
    expect(failed, isEmpty);
  });

  test('mot oublié : faux, puis juste une fois redit', () {
    final v = _Voice(tawba)
      ..say(0, wa)
      ..say(wa + 1, wa + 3);
    expect(v.flagged, {wa});
    // Le mot seul.
    v.say(wa, wa + 1);
    expect(v.red[wa], isFalse);
    v.say(wa + 1, wa + 8);
    expect(v.flagged, {wa});
  });

  test('mot oublié, puis reprise de plus haut', () {
    final v = _Voice(tawba)
      ..say(0, wa)
      ..say(wa + 1, wa + 3)
      ..say(wa - 3, wa + 8);
    expect(v.flagged, {wa});
    expect(v.red[wa], isFalse);
  });

  test('mot oublié et jamais redit : reste faux, le suivi continue', () {
    final v = _Voice(tawba)
      ..say(0, wa)
      ..say(wa + 1, wa + 20);
    expect(v.red[wa], isTrue);
    expect(v.green, containsAll(_range(wa + 1, wa + 19)));
  });

  test('mot remplacé par un autre : faux', () {
    final v = _Voice(tawba)
      ..say(0, wa)
      ..say(12, 13)
      ..say(wa + 1, wa + 8);
    expect(v.red[wa], isTrue);
  });

  test('avant-dernier mot du passage oublié', () {
    final v = _Voice(tawba, end: wa + 1)
      ..say(0, wa)
      ..say(wa + 1, wa + 2);
    expect(v.red[wa], isTrue);
    expect(v.red[wa + 1], isFalse);
  });

  test('révision : le moteur se perd entre deux passages éloignés', () {
    // Une seule plage pour deux passages : plus rien n'est reconnu.
    final lost = _Voice(mulk, end: 100)
      ..say(0, 20)
      ..say(80, 100);
    expect(lost.green.where((w) => w >= 80), isEmpty);
    // Replacé au début du second passage, il suit.
    final v = _Voice(mulk, end: 19)
      ..say(0, 20)
      ..follow(80, 99)
      ..say(80, 100);
    expect(v.flagged, isEmpty);
    expect(v.green, containsAll({..._range(0, 20), ..._range(80, 100)}));
  });
}
