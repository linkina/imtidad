import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../audio/warsh_hafs_audio.g.dart';
import '../quran/quran_repository.dart';

/// Tafsirs proposés, copiés tels quels (voir docs/sources.md).
enum TafsirEdition {
  mukhtasarAr('mukhtasar_ar', 'ar', 'المختصر'),
  muyassarAr('muyassar_ar', 'ar', 'التفسير الميسر'),
  mukhtasarFr('mukhtasar_fr', 'fr', 'Français'),
  mukhtasarEn('mukhtasar_en', 'en', 'English');

  const TafsirEdition(this.file, this.language, this.label);

  final String file;
  final String language;
  final String label;

  String get asset => 'assets/tafsir/$file.json';

  /// Tafsir proposé d'abord pour la langue de l'app.
  static TafsirEdition forLanguage(String code) =>
      values.firstWhere((e) => e.language == code, orElse: () => mukhtasarAr);
}

/// Un récit de سبب نزول, repris mot pour mot avec sa note (source et
/// jugement). Les numéros de versets suivent le compte Hafs.
class NuzulNarration {
  NuzulNarration.fromJson(Map<String, dynamic> json)
    : sura = json['s'] as int,
      first = json['a'] as int,
      last = json['b'] as int,
      text = json['t'] as String,
      grading = (json['g'] as List).cast<String>();

  final int sura;
  final int first;
  final int last;
  final String text;
  final List<String> grading;
}

/// Récits gardés, rangés par sourate.
class NuzulText {
  NuzulText(List<NuzulNarration> all) {
    for (final n in all) {
      (_bySura[n.sura] ??= []).add(n);
    }
  }

  final _bySura = <int, List<NuzulNarration>>{};

  Iterable<int> get suras => _bySura.keys;

  List<NuzulNarration> ofSura(int sura) => _bySura[sura] ?? const [];

  /// Récits du verset [verse] de la riwaya affichée.
  List<NuzulNarration> ofVerse(Riwaya riwaya, int sura, int verse) {
    final hafs = hafsVerses(riwaya, sura, verse);
    return [
      for (final n in ofSura(sura))
        if (hafs.any((v) => v >= n.first && v <= n.last)) n,
    ];
  }
}

/// Versets du compte Hafs qui correspondent au verset [verse] de [riwaya].
/// Les tafsirs et les récits suivent ce compte. Un verset Warsh qui est la
/// suite d'un verset Hafs renvoie ce verset Hafs.
List<int> hafsVerses(Riwaya riwaya, int sura, int verse) {
  final map = riwaya == Riwaya.warsh ? warshHafsAudioFiles[sura] : null;
  if (map == null) return [verse];
  for (var v = verse; v >= 1; v--) {
    final files = map[v - 1];
    if (files.isNotEmpty) return v == verse ? files : [files.last];
  }
  return [verse];
}

/// Premier et dernier versets de [riwaya] pour les versets Hafs [first] à
/// [last].
(int, int) riwayaVerses(Riwaya riwaya, int sura, int first, int last) {
  final map = riwaya == Riwaya.warsh ? warshHafsAudioFiles[sura] : null;
  if (map == null) return (first, last);
  final found = [
    for (var v = 1; v <= map.length; v++)
      if (hafsVerses(riwaya, sura, v).any((h) => h >= first && h <= last)) v,
  ];
  return found.isEmpty ? (first, last) : (found.first, found.last);
}

class TafsirRepository {
  TafsirRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final _editions = <TafsirEdition, Future<List<List<String>>>>{};
  Future<NuzulText>? _nuzul;

  /// Récits déjà chargés, ou null (les boutons attendent le chargement).
  NuzulText? nuzulOrNull;

  /// Texte d'un tafsir : [sourate - 1][verset Hafs - 1]. Un échec n'est pas
  /// gardé en mémoire : la prochaine ouverture réessaie.
  Future<List<List<String>>> load(TafsirEdition edition) =>
      _editions.putIfAbsent(
        edition,
        () => _load(edition).catchError((Object e, StackTrace st) {
          _editions.remove(edition);
          Error.throwWithStackTrace(e, st);
        }),
      );

  Future<List<List<String>>> _load(TafsirEdition edition) async => compute(
    parseTafsir,
    await _bundle.loadString(edition.asset, cache: false),
  );

  Future<NuzulText> loadNuzul() =>
      _nuzul ??= _loadNuzul().catchError((Object e, StackTrace st) {
        _nuzul = null;
        Error.throwWithStackTrace(e, st);
      });

  Future<NuzulText> _loadNuzul() async => nuzulOrNull = parseNuzul(
    await _bundle.loadString('assets/tafsir/asbab_ar.json', cache: false),
  );
}

List<List<String>> parseTafsir(String json) => [
  for (final sura in jsonDecode(json) as List) (sura as List).cast<String>(),
];

NuzulText parseNuzul(String json) => NuzulText([
  for (final n in jsonDecode(json) as List)
    NuzulNarration.fromJson(n as Map<String, dynamic>),
]);

final tafsirRepository = TafsirRepository();

/// Prépare les récits avant la lecture. Sans eux, la lecture s'ouvre quand
/// même, sans les boutons « أسباب النزول ».
Future<void> loadNuzulQuietly() async {
  try {
    await tafsirRepository.loadNuzul();
  } catch (e) {
    debugPrint('أسباب النزول illisibles : $e');
  }
}
