import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Source de lecture pour un enregistrement du tasmi3. Avec
/// just_audio_background, chaque source doit porter un [MediaItem] :
/// sans lui, la lecture échoue sans rien jouer.
AudioSource recordingSource(
  String path, {
  required String id,
  required String title,
  bool web = false,
}) {
  final tag = MediaItem(id: id, title: title);
  return web
      ? AudioSource.uri(Uri.parse(path), tag: tag)
      : AudioSource.file(path, tag: tag);
}

/// L'enregistrement [id] est-il la source chargée ([sequence] du lecteur) ?
bool isRecordingLoaded(List<IndexedAudioSource> sequence, String? id) =>
    id != null &&
    sequence.length == 1 &&
    sequence.first.tag is MediaItem &&
    (sequence.first.tag as MediaItem).id == id;
