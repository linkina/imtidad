import 'package:flutter/services.dart';

import 'kfgqpc_document.dart';
import 'quran_repository.dart';

/// Limites des juz' et des quarts de hizb, en index globaux de versets.
///
/// Hafs : signes ۞ du texte officiel, complétés par les métadonnées Tanzil
/// (CC BY) pour les quarts qui commencent une sourate.
/// Warsh : huitièmes de hizb (athman) d'après les signes ۞ du texte officiel,
/// complétés et corrigés selon le mushaf Warsh imprimé du Complexe Roi Fahd
/// (vérifié par Sarah le 12/12/2026), voir [warshSuraStartEighths].
class QuranDivisions {
  QuranDivisions({
    required this.juzStarts,
    required this.quarterStarts,
    this.eighthStarts,
  }) : assert(juzStarts.length == 30),
       assert(quarterStarts.length == 240),
       assert(eighthStarts == null || eighthStarts.length == 480);

  /// Warsh : premier verset de chaque huitième de hizb (480 valeurs).
  final List<int>? eighthStarts;

  /// Premier verset de chaque juz' (30 valeurs croissantes).
  final List<int> juzStarts;

  /// Premier verset de chaque quart de hizb (240 valeurs croissantes).
  final List<int> quarterStarts;

  /// Premier verset de chaque hizb (60 valeurs).
  List<int> get hizbStarts => [
    for (var i = 0; i < 240; i += 4) quarterStarts[i],
  ];

  /// Juz' (1 à 30) du verset d'index [index].
  int juzOf(int index) => _position(juzStarts, index) + 1;

  /// Quart de hizb (1 à 240) du verset d'index [index].
  int quarterOf(int index) => _position(quarterStarts, index) + 1;

  /// Hizb (1 à 60) du verset d'index [index].
  int hizbOf(int index) => (quarterOf(index) - 1) ~/ 4 + 1;

  static int _position(List<int> starts, int index) {
    var lo = 0, hi = starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (starts[mid] <= index) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  static const tanzilMetadataAsset = 'assets/quran/tanzil/quran-data.xml';

  static final _cache = <Riwaya, Future<QuranDivisions?>>{};

  /// Limites pour [riwaya], ou null si elles ne sont pas encore disponibles.
  static Future<QuranDivisions?> load(
    Riwaya riwaya,
    QuranText text, {
    AssetBundle? bundle,
  }) => _cache.putIfAbsent(
    riwaya,
    () => _load(riwaya, text, bundle).catchError((Object e, StackTrace st) {
      // Pas de cache pour un échec : on réessaiera à la prochaine ouverture.
      _cache.remove(riwaya);
      Error.throwWithStackTrace(e, st);
    }),
  );

  static Future<QuranDivisions?> _load(
    Riwaya riwaya,
    QuranText text,
    AssetBundle? bundle,
  ) async {
    if (riwaya == Riwaya.warsh) return fromWarshText(text);
    final xml = await (bundle ?? rootBundle).loadString(tanzilMetadataAsset);
    return fromTanzilXml(xml, text);
  }

  /// Warsh : sourates dont le début ouvre un huitième de hizb sans signe ۞
  /// dans le document officiel (la Fatiha comprise). Confirmé sur le mushaf
  /// Warsh imprimé du Complexe Roi Fahd.
  static const warshSuraStartEighths = [
    1, 6, 14, 15, 16, 17, 18, 20, 21, 22, 23, 26, 28, 33, 34, 38, 40, 45, //
    46, 49, 51, 55, 56, 58, 60, 61, 62, 63, 65, 66, 67, 70, 72, 75, 76, 78, //
    79, 81, 82, 87, 90, 92, 94, 98, 106,
  ];

  /// Warsh : huitièmes que le mushaf imprimé place un verset plus tôt que le
  /// signe ۞ du document (sourate, verset du document → verset du mushaf).
  static const warshMovedEighths = [(2, 226, 225), (7, 200, 199)];

  /// Warsh : 480 huitièmes → 240 quarts (deux huitièmes par quart).
  static QuranDivisions fromWarshText(QuranText text) {
    final starts = <int>{
      for (var i = 0; i < text.allVerses.length; i++)
        if (text.allVerses[i].text.contains('۞')) i,
    };
    for (final (sura, from, to) in warshMovedEighths) {
      if (!starts.remove(text.indexOf(sura, from))) {
        throw KfgqpcFormatException('pas de ۞ en $sura:$from');
      }
      starts.add(text.indexOf(sura, to));
    }
    for (final sura in warshSuraStartEighths) {
      starts.add(text.indexOf(sura, 1));
    }
    final eighths = starts.toList()..sort();
    if (eighths.length != 480) {
      throw KfgqpcFormatException(
        '${eighths.length} huitièmes de hizb au lieu de 480',
      );
    }
    final quarters = [for (var i = 0; i < 480; i += 2) eighths[i]];
    return QuranDivisions(
      juzStarts: [for (var j = 0; j < 30; j++) quarters[j * 8]],
      quarterStarts: quarters,
      eighthStarts: eighths,
    );
  }

  /// Quarts de hizb : chaque verset du texte officiel qui porte le signe ۞,
  /// plus les quarts que Tanzil fait commencer au début d'une sourate (le
  /// texte officiel n'y met pas de signe). Le texte officiel l'emporte en
  /// cas d'écart (par exemple 15:49, où Tanzil indique 15:50).
  static QuranDivisions fromTanzilXml(String xml, QuranText text) {
    final starts = <int>{
      for (var i = 0; i < text.allVerses.length; i++)
        if (text.allVerses[i].text.contains('۞')) i,
    };
    for (final m in RegExp(
      r'<quarter index="\d+" sura="(\d+)" aya="(\d+)"',
    ).allMatches(xml)) {
      if (m.group(2) == '1') {
        starts.add(text.indexOf(int.parse(m.group(1)!), 1));
      }
    }
    final quarters = starts.toList()..sort();
    if (quarters.length != 240) {
      throw KfgqpcFormatException(
        '${quarters.length} quarts de hizb au lieu de 240',
      );
    }
    return QuranDivisions(
      juzStarts: [for (var j = 0; j < 30; j++) quarters[j * 8]],
      quarterStarts: quarters,
    );
  }
}
