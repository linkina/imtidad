import '../quran/quran_repository.dart';

/// Une récitation verset par verset.
class Reciter {
  const Reciter({
    required this.id,
    required this.nameAr,
    required this.nameLatin,
    required this.riwaya,
    required this.urlPattern,
    required this.credit,
  });

  final String id;
  final String nameAr;
  final String nameLatin;
  final Riwaya riwaya;

  /// Adresse d'un verset : {sss} = sourate sur 3 chiffres, {vvv} = verset
  /// sur 3 chiffres (numérotation de la riwaya).
  final String urlPattern;

  /// Mention de la source et de la licence, affichée dans l'app.
  final String credit;

  Uri verseUrl(int sura, int verse) => Uri.parse(
    urlPattern
        .replaceAll('{sss}', sura.toString().padLeft(3, '0'))
        .replaceAll('{vvv}', verse.toString().padLeft(3, '0')),
  );
}

/// Récitations proposées. Une source n'est ajoutée qu'avec une licence ou
/// une autorisation écrite pour l'usage dans l'app.
const List<Reciter> reciters = [];

List<Reciter> recitersFor(Riwaya riwaya) =>
    reciters.where((r) => r.riwaya == riwaya).toList();

/// Réglages d'une écoute : plage de versets, répétitions, pause, vitesse.
class PlaybackPlan {
  const PlaybackPlan({
    required this.from,
    required this.to,
    this.verseRepeat = 1,
    this.rangeRepeat = 1,
    this.pause = Duration.zero,
    this.speed = 1.0,
  });

  /// Index globaux (dans l'ordre du mushaf) du premier et du dernier verset.
  final int from;
  final int to;
  final int verseRepeat;
  final int rangeRepeat;
  final Duration pause;
  final double speed;

  int get verseCount => to - from + 1;

  /// Ordre de lecture : la plage [rangeRepeat] fois, chaque verset
  /// [verseRepeat] fois de suite.
  List<int> get sequence => [
    for (var r = 0; r < rangeRepeat; r++)
      for (var i = from; i <= to; i++)
        for (var k = 0; k < verseRepeat; k++) i,
  ];

  PlaybackPlan copyWith({
    int? from,
    int? to,
    int? verseRepeat,
    int? rangeRepeat,
    Duration? pause,
    double? speed,
  }) => PlaybackPlan(
    from: from ?? this.from,
    to: to ?? this.to,
    verseRepeat: verseRepeat ?? this.verseRepeat,
    rangeRepeat: rangeRepeat ?? this.rangeRepeat,
    pause: pause ?? this.pause,
    speed: speed ?? this.speed,
  );
}
