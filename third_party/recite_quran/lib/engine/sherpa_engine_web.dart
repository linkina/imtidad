// Imtidad : moteur non disponible sur le web (le tasmi3 IA est réservé à
// Android). Ce fichier remplace la version WebAssembly du paquet d'origine.
import 'dart:async';
import 'dart:typed_data';

class TranscriptionResult {
  final String text;
  final bool isFinal;
  final int startTime;
  final List<String> tokens;
  final List<double> timestamps;
  final int streamEpoch;

  TranscriptionResult({
    required this.text,
    this.isFinal = false,
    this.startTime = 0,
    this.tokens = const [],
    this.timestamps = const [],
    this.streamEpoch = 0,
  });
}

class SherpaEngine {
  bool get isInitialized => false;
  int get currentStreamEpoch => 0;
  Stream<TranscriptionResult> get transcriptionStream => const Stream.empty();
  Future<bool> isModelCached() async => false;
  Future<void> preExtractAssets() async {}
  Future<void> initialize() =>
      Future.error(UnsupportedError('Tasmi3 IA indisponible sur le web'));
  bool transcribe(Float32List audioChunk, {bool isFinal = false}) => false;
  void resetBuffer() {}
  void flushThenReset() {}
  void destroy() {}
}
