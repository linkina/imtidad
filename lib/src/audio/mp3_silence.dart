import 'dart:typed_data';

/// Format d'un fichier MP3 (MPEG Layer III), lu dans l'en-tête de sa
/// première trame.
///
/// Sert à fabriquer le silence entre deux versets dans le MÊME format que
/// la récitation : passer d'un MP3 à un silence d'un autre format (WAV
/// 16 kHz mono) oblige le lecteur Android à refaire sa sortie audio, et le
/// début du verset suivant peut alors se perdre.
class Mp3Format {
  const Mp3Format({
    required this.version,
    required this.sampleRateIndex,
    required this.channelMode,
    required this.bitrateIndex,
  });

  /// Bits de version de l'en-tête : 3 = MPEG-1, 2 = MPEG-2, 0 = MPEG-2.5.
  final int version;
  final int sampleRateIndex;

  /// 0 stéréo, 1 joint stereo, 2 double canal, 3 mono.
  final int channelMode;
  final int bitrateIndex;

  static const _rates = {
    3: [44100, 48000, 32000],
    2: [22050, 24000, 16000],
    0: [11025, 12000, 8000],
  };

  static const _kbpsV1 = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, //
  ];
  static const _kbpsV2 = [
    0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, //
  ];

  bool get mpeg1 => version == 3;
  bool get mono => channelMode == 3;
  int get sampleRate => _rates[version]![sampleRateIndex];
  int get channels => mono ? 1 : 2;
  int get bitrate => (mpeg1 ? _kbpsV1 : _kbpsV2)[bitrateIndex] * 1000;

  /// Échantillons par trame (Layer III).
  int get samplesPerFrame => mpeg1 ? 1152 : 576;

  /// Taille d'une trame sans octet de remplissage.
  int get frameLength => (mpeg1 ? 144 : 72) * bitrate ~/ sampleRate;

  /// Taille des « side info » qui suivent l'en-tête (sans CRC).
  int get sideInfoLength => mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17);

  /// Clé courte pour nommer le fichier de silence.
  String get key =>
      'v${version}r${sampleRateIndex}c${channelMode}b$bitrateIndex';

  /// En-tête d'une trame (sans CRC ni remplissage).
  Uint8List get header => Uint8List.fromList([
    0xFF,
    0xE0 | (version << 3) | (1 << 1) | 1, // Layer III, sans CRC
    (bitrateIndex << 4) | (sampleRateIndex << 2),
    channelMode << 6,
  ]);

  /// Lit l'en-tête de la première trame MP3 de [bytes] (début du fichier).
  /// Passe le tag ID3v2 et les octets nuls ou parasites. Une trame n'est
  /// retenue que si la suivante est bien à sa place, pour ne pas prendre
  /// des données au hasard pour un en-tête. Null si rien n'est trouvé.
  static Mp3Format? read(Uint8List bytes) {
    var i = 0;
    if (bytes.length >= 10 &&
        bytes[0] == 0x49 && // I
        bytes[1] == 0x44 && // D
        bytes[2] == 0x33) {
      // 3
      final size =
          (bytes[6] & 0x7F) << 21 |
          (bytes[7] & 0x7F) << 14 |
          (bytes[8] & 0x7F) << 7 |
          (bytes[9] & 0x7F);
      i = 10 + size + ((bytes[5] & 0x10) != 0 ? 10 : 0);
    }
    for (; i + 4 <= bytes.length; i++) {
      final f = _parse(bytes, i);
      if (f == null) continue;
      final pad = (bytes[i + 2] >> 1) & 1;
      final next = i + f.frameLength + pad;
      if (next + 4 > bytes.length) return f;
      final g = _parse(bytes, next);
      if (g != null &&
          g.version == f.version &&
          g.sampleRateIndex == f.sampleRateIndex) {
        return f;
      }
    }
    return null;
  }

  static Mp3Format? _parse(Uint8List b, int i) {
    if (b[i] != 0xFF || (b[i + 1] & 0xE0) != 0xE0) return null;
    final version = (b[i + 1] >> 3) & 3;
    final layer = (b[i + 1] >> 1) & 3;
    final bitrateIndex = b[i + 2] >> 4;
    final sampleRateIndex = (b[i + 2] >> 2) & 3;
    if (version == 1 || layer != 1) return null; // réservé, pas Layer III
    if (bitrateIndex == 0 || bitrateIndex == 15 || sampleRateIndex == 3) {
      return null;
    }
    final f = Mp3Format(
      version: version,
      sampleRateIndex: sampleRateIndex,
      channelMode: b[i + 3] >> 6,
      bitrateIndex: bitrateIndex,
    );
    return f.frameLength >= 4 + f.sideInfoLength ? f : null;
  }
}

/// Silence MP3 d'au moins [milliseconds], au format [f] : des trames dont
/// les « side info » et les données sont à zéro, ce qui se décode en
/// silence numérique.
Uint8List silentMp3(Mp3Format f, int milliseconds) {
  final samples = f.sampleRate * milliseconds / 1000;
  final frames = (samples / f.samplesPerFrame).ceil().clamp(1, 1 << 20);
  final len = f.frameLength;
  final out = Uint8List(frames * len);
  final header = f.header;
  for (var k = 0; k < frames; k++) {
    out.setRange(k * len, k * len + 4, header);
  }
  return out;
}
