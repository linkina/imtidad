import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/recitation.dart';
import 'package:imtidad/src/audio/sura_timings.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  const api =
      '[{"ayah":0,"start_time":0,"end_time":6134},'
      '{"ayah":1,"start_time":6670,"end_time":14865,"polygon":null},'
      '{"ayah":2,"start_time":15720,"end_time":24465}]';

  test('lecture de la réponse de l\'API et forme enregistrée', () {
    final t = SuraTimings.parseApi(api);
    expect(t.length, 3);
    expect(t[1], (ayah: 1, start: 6670, end: 14865));
    expect(SuraTimings.decode(SuraTimings.encode(t)), t);
  });

  test('la numérotation doit être celle de notre texte', () {
    final t = SuraTimings.parseApi(api);
    expect(SuraTimings.problem(t, 2), isNull);
    expect(SuraTimings.problem(t, 3), contains('2 versets au lieu de 3'));
  });

  test('portion jouée pour un verset', () {
    final t = SuraTimings.parseApi(api);
    expect(SuraTimings.clip(t, 2), (
      const Duration(milliseconds: 15720),
      const Duration(milliseconds: 24465),
    ));
    // Premier verset au début de l'écoute : basmala comprise.
    expect(SuraTimings.clip(t, 1, withIntro: true).$1, Duration.zero);
    expect(SuraTimings.clip(t, 1).$1, const Duration(milliseconds: 6670));
  });

  test('récitateurs MP3Quran en Hafs et en Warsh', () {
    final warsh = recitersFor(Riwaya.warsh).where((r) => r.wholeSura);
    final hafs = recitersFor(Riwaya.hafs).where((r) => r.wholeSura);
    expect(warsh.length, greaterThanOrEqualTo(10));
    expect(hafs.length, greaterThanOrEqualTo(100));
    expect({for (final r in reciters) r.id}.length, reciters.length);
    final qazabri = warsh.firstWhere((r) => r.timingRead == 80);
    expect(
      qazabri.suraUrl(2).toString(),
      'https://cdn.mp3quran.net/audio/omar-kazabri/r1/002.mp3',
    );
    expect(qazabri.credit, contains('MP3Quran.net'));
  });
}
