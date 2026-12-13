// Imtidad : micro du tasmi3 IA non disponible sur le web.
import 'dart:typed_data';

class AudioProcessor {
  Future<void> start({
    required void Function(Float32List chunk, bool isFinal) onChunk,
  }) =>
      Future.error(UnsupportedError('Tasmi3 IA indisponible sur le web'));
  void clearBuffer() {}
  Future<void> stop() async {}
}
