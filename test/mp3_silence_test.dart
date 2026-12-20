import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/mp3_silence.dart';

void main() {
  const stereo44 = Mp3Format(
    version: 3,
    sampleRateIndex: 0,
    channelMode: 1,
    bitrateIndex: 9,
  );

  test('le silence garde le format de la récitation', () {
    final bytes = silentMp3(stereo44, 3000);
    expect(stereo44.sampleRate, 44100);
    expect(stereo44.channels, 2);
    expect(stereo44.frameLength, 417);
    // 3 s à 44,1 kHz = 115 trames de 1152 échantillons.
    expect(bytes.length, 115 * 417);
    final back = Mp3Format.read(bytes)!;
    expect(back.key, stereo44.key);
    // Après l'en-tête : side info et données à zéro.
    expect(bytes.sublist(4, 417).every((b) => b == 0), isTrue);
  });

  test('passe le tag ID3 et les octets nuls du début', () {
    const mono22 = Mp3Format(
      version: 2,
      sampleRateIndex: 0,
      channelMode: 3,
      bitrateIndex: 4,
    );
    final frames = silentMp3(mono22, 500);
    final id3 = Uint8List.fromList([
      0x49, 0x44, 0x33, 4, 0, 0, 0, 0, 0, 20, //
      ...List.filled(20, 0x55),
    ]);
    final file = Uint8List.fromList([
      ...id3,
      ...List.filled(417, 0),
      ...frames,
    ]);
    final f = Mp3Format.read(file)!;
    expect(f.sampleRate, 22050);
    expect(f.mono, isTrue);
    expect(f.samplesPerFrame, 576);
  });

  test('rien de reconnu dans des données quelconques', () {
    expect(Mp3Format.read(Uint8List.fromList(List.filled(4000, 0x12))), isNull);
    expect(Mp3Format.read(Uint8List(0)), isNull);
  });
}
