import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'mp3quran_reciters.g.dart';
import 'warsh_hafs_audio.g.dart';

/// Une récitation : verset par verset ([urlPattern]), ou sourate entière
/// avec minutages par verset ([suraServer] + [timingRead] pour MP3Quran.net,
/// ou [suraServer] + [timingAsset] pour des minutages livrés avec l'app).
class Reciter {
  const Reciter({
    required this.id,
    required this.nameAr,
    required this.nameLatin,
    required this.riwaya,
    this.urlPattern = '',
    required this.credit,
    this.approved = true,
    this.hafsFiles = false,
    this.suraServer,
    this.timingRead,
    this.timingAsset,
  });

  /// Récitation de MP3Quran.net : un fichier par sourate + minutages.
  factory Reciter.mp3Quran(
    Riwaya riwaya,
    String nameAr,
    String nameLatin,
    String server,
    int read,
  ) => Reciter(
    id: 'mp3q-$read',
    nameAr: nameAr,
    nameLatin: nameLatin,
    riwaya: riwaya,
    credit: 'Récitateur : $nameLatin ($nameAr). Source : MP3Quran.net.',
    suraServer: server,
    timingRead: read,
  );

  /// Dossier des fichiers de sourates (sans « / » final) : {001…114}.mp3.
  final String? suraServer;

  /// Identifiant de la lecture pour les minutages (API ayat_timing).
  final int? timingRead;

  /// Minutages livrés avec l'app (calculés par tool/audio_timings), pour une
  /// source qui n'en publie pas : {"sourate": [[verset, début, fin]…]}.
  final String? timingAsset;

  /// Un fichier par sourate, découpé en versets grâce aux minutages.
  bool get wholeSura => suraServer != null;

  Uri suraUrl(int sura) =>
      Uri.parse('$suraServer/${sura.toString().padLeft(3, '0')}.mp3');

  /// Nom à afficher : arabe dans l'app en arabe, sinon latin.
  String displayName(String languageCode) =>
      languageCode == 'ar' ? nameAr : nameLatin;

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

  /// Fichiers découpés et numérotés selon le compte Hafs, alors que la
  /// récitation est en Warsh (cas d'EveryAyah : Al-Baqara a 286 fichiers
  /// pour 285 versets Warsh). Voir [audioFilesFor].
  final bool hafsFiles;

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
final List<Reciter> reciters = [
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
    hafsFiles: true,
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
    hafsFiles: true,
  ),
  // Internet Archive : sourates entières, sans minutages publiés. Ils sont
  // calculés par tool/audio_timings. Demande de Sarah (22/12/2026).
  Reciter(
    id: 'warsh-daghouch',
    nameAr: 'عبد الكريم الدغوش',
    nameLatin: 'Abdelkarim Edghouch',
    riwaya: Riwaya.warsh,
    credit:
        'Récitateur : Abdelkarim Edghouch (riwaya Warsh). '
        'Source : Internet Archive (archive.org).',
    suraServer:
        'https://archive.org/download/Yolyo20536356835683565638568568856888',
    timingAsset: 'assets/audio/timings/warsh-daghouch.json',
  ),
  // MP3Quran.net : sourates entières avec minutages par verset (Hafs et
  // Warsh). Décision de Sarah (19/12/2026) : app gratuite, sans pub ni
  // vente, source citée.
  for (final (riwaya, ar, latin, server, read) in mp3QuranReads)
    Reciter.mp3Quran(riwaya, ar, latin, server, read),
];

/// Correspondance verset Warsh → fichiers, ou null si verset n = fichier n.
List<List<int>>? _warshFiles(Reciter r, int sura, int verseCount) {
  if (!r.hafsFiles) return null;
  final m = warshHafsAudioFiles[sura];
  return m != null && m.length == verseCount ? m : null;
}

/// Fichiers audio qui commencent dans le verset [verse] de [sura] (souvent
/// un seul, parfois deux quand Warsh réunit deux versets Hafs, ou aucun
/// quand le verset Warsh est la suite du fichier précédent).
List<int> audioFilesFor(Reciter r, Sura sura, int verse) =>
    _warshFiles(r, sura.number, sura.verses.length)?[verse - 1] ?? [verse];

/// Fichier où commence le verset [verse] (pour démarrer l'écoute sur un
/// verset qui est la suite d'un fichier).
int audioFileContaining(Reciter r, Sura sura, int verse) {
  final m = _warshFiles(r, sura.number, sura.verses.length);
  if (m == null) return verse;
  for (var v = verse; v >= 1; v--) {
    if (m[v - 1].isNotEmpty) return m[v - 1].last;
  }
  return 1;
}

/// Tous les fichiers audio de la sourate, dans l'ordre.
List<int> audioFilesOfSura(Reciter r, Sura sura) =>
    _warshFiles(
      r,
      sura.number,
      sura.verses.length,
    )?.expand((f) => f).toList() ??
    [for (final v in sura.verses) v.number];

List<Reciter> recitersFor(Riwaya riwaya) =>
    reciters.where((r) => r.riwaya == riwaya && r.approved).toList();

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
