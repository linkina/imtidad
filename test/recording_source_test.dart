import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:imtidad/src/audio/recording_source.dart';

void main() {
  test("l'enregistrement porte un MediaItem (exigé par la lecture en arrière-plan)", () {
    final file = recordingSource(
      '/tmp/tasmi3.m4a',
      id: 'tasmi3:1',
      title: 'Ma récitation',
    );
    expect(file, isA<ProgressiveAudioSource>());
    final tag = (file as UriAudioSource).tag;
    expect(tag, isA<MediaItem>());
    expect((tag as MediaItem).id, 'tasmi3:1');
    expect(file.uri.scheme, 'file');

    final web = recordingSource(
      'blob:https://x/1',
      id: 'tasmi3:2',
      title: 't',
      web: true,
    ) as UriAudioSource;
    expect(web.uri.scheme, 'blob');
    expect(web.tag, isA<MediaItem>());
  });

  test("l'enregistrement chargé est reconnu, pas la récitation", () {
    final mine = recordingSource(
      '/tmp/a.m4a',
      id: 'tasmi3:1',
      title: 't',
    ) as IndexedAudioSource;
    final other = AudioSource.uri(
      Uri.parse('https://x/001001.mp3'),
      tag: MediaItem(id: 'reciter:0', title: '1:1'),
    );
    expect(isRecordingLoaded([mine], 'tasmi3:1'), isTrue);
    expect(isRecordingLoaded([mine], 'tasmi3:2'), isFalse);
    expect(isRecordingLoaded([other], 'tasmi3:1'), isFalse);
    expect(isRecordingLoaded([mine, other], 'tasmi3:1'), isFalse);
    expect(isRecordingLoaded(const [], 'tasmi3:1'), isFalse);
    expect(isRecordingLoaded([mine], null), isFalse);
  });
}
