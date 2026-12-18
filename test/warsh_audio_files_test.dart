import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/recitation.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  final hafs = KfgqpcDocument.parse(File(Riwaya.hafs.asset).readAsBytesSync());
  final warsh = KfgqpcDocument.parse(
    File(Riwaya.warsh.asset).readAsBytesSync(),
  );
  final dosary = reciters.firstWhere((r) => r.id == 'warsh-dosary');
  final alafasy = reciters.firstWhere((r) => r.id == 'qf-alafasy');

  test(
    'Warsh EveryAyah : chaque fichier Hafs une seule fois, dans l\'ordre',
    () {
      for (var s = 1; s <= 114; s++) {
        final files = audioFilesOfSura(dosary, warsh.suras[s - 1]);
        expect(files, [
          for (var n = 1; n <= hafs.suras[s - 1].verses.length; n++) n,
        ], reason: 'sourate $s');
      }
    },
  );

  test('exemples connus', () {
    final fatiha = warsh.suras[0];
    final baqara = warsh.suras[1];
    // Warsh ne compte pas la basmala : 1:1 joue basmala + الحمد لله.
    expect(audioFilesFor(dosary, fatiha, 1), [1, 2]);
    expect(audioFilesFor(dosary, fatiha, 7), isEmpty);
    expect(audioFileContaining(dosary, fatiha, 7), 7);
    // Al-Baqara : الٓمٓ n'est pas un verset à part en Warsh.
    expect(audioFilesFor(dosary, baqara, 1), [1, 2]);
    expect(audioFilesFor(dosary, baqara, 85), [86]);
    expect(audioFilesFor(dosary, baqara, 285), [286]);
  });

  test('Hafs : verset n = fichier n', () {
    final baqara = hafs.suras[1];
    expect(audioFilesFor(alafasy, baqara, 85), [85]);
    expect(audioFilesOfSura(alafasy, baqara).length, 286);
  });
}
