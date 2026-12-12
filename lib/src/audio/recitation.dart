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
    this.approved = true,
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

  /// Licence ou autorisation écrite obtenue. Sinon, la récitation est
  /// prête dans le code mais n'est pas proposée.
  final bool approved;

  Uri verseUrl(int sura, int verse) => Uri.parse(
    urlPattern
        .replaceAll('{sss}', sura.toString().padLeft(3, '0'))
        .replaceAll('{vvv}', verse.toString().padLeft(3, '0')),
  );
}

const _qfCredit =
    'Récitation diffusée par Quran Foundation (quran.foundation), '
    'avec ses conditions pour les développeurs.';

/// Récitations. Une source n'est proposée qu'avec une licence ou une
/// autorisation écrite pour l'usage dans l'app ([Reciter.approved]).
const List<Reciter> reciters = [
  // Hafs : Quran Foundation (crédit de QF et du récitateur obligatoire).
  Reciter(
    id: 'qf-alafasy',
    nameAr: 'مشاري راشد العفاسي',
    nameLatin: 'Mishary Rashid Alafasy',
    riwaya: Riwaya.hafs,
    urlPattern: 'https://verses.quran.foundation/Alafasy/mp3/{sss}{vvv}.mp3',
    credit: '$_qfCredit Récitateur : Mishary Rashid Alafasy.',
  ),
  // Warsh : fichiers d'EveryAyah, publiés le 2026-12-12 à la demande de
  // Sarah sans attendre de réponse écrite (aucune licence affichée).
  Reciter(
    id: 'warsh-dosary',
    nameAr: 'إبراهيم الدوسري',
    nameLatin: 'Ibrahim Al-Dosary',
    riwaya: Riwaya.warsh,
    urlPattern:
        'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/'
        '{sss}{vvv}.mp3',
    credit: 'Récitateur : Ibrahim Al-Dosary (riwaya Warsh). Source : EveryAyah.com.',
  ),
  Reciter(
    id: 'warsh-jazairi',
    nameAr: 'ياسين الجزائري',
    nameLatin: 'Yassin Al-Jazairi',
    riwaya: Riwaya.warsh,
    urlPattern:
        'https://everyayah.com/data/warsh/warsh_yassin_al_jazaery_64kbps/'
        '{sss}{vvv}.mp3',
    credit: 'Récitateur : Yassin Al-Jazairi (riwaya Warsh). Source : EveryAyah.com.',
  ),
];

/// APK de test (pour Sarah seulement) : les récitations en attente
/// d'autorisation y sont visibles. Jamais dans l'AAB du Play Store.
const testBuild = bool.fromEnvironment('IMTIDAD_TEST_BUILD');

List<Reciter> recitersFor(Riwaya riwaya) => reciters
    .where((r) => r.riwaya == riwaya && (r.approved || testBuild))
    .toList();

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
