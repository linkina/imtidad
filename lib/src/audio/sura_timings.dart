import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'recitation.dart';

/// Début et fin d'un verset dans le fichier de la sourate (millisecondes).
/// [ayah] 0 = ce qui précède le premier verset (isti'adha, basmala).
typedef VerseTiming = ({int ayah, int start, int end});

/// Minutages par verset d'une sourate entière (API de MP3Quran.net).
class SuraTimings {
  SuraTimings._();

  static Uri apiUrl(int read, int sura) => Uri.parse(
    'https://mp3quran.net/api/v3/ayat_timing?surah=$sura&read=$read',
  );

  /// Réponse de l'API : liste de {ayah, start_time, end_time, …}.
  static List<VerseTiming> parseApi(String body) => [
    for (final e in jsonDecode(body) as List)
      (
        ayah: (e['ayah'] as num).toInt(),
        start: (e['start_time'] as num?)?.toInt() ?? 0,
        end: (e['end_time'] as num?)?.toInt() ?? 0,
      ),
  ];

  /// Problème des minutages pour une sourate de [verseCount] versets, ou
  /// null s'ils suivent exactement la numérotation de notre texte.
  static String? problem(List<VerseTiming> t, int verseCount) {
    final numbers = [
      for (final x in t)
        if (x.ayah > 0) x.ayah,
    ];
    if (numbers.length != verseCount) {
      return 'minutages : ${numbers.length} versets au lieu de $verseCount';
    }
    for (var i = 0; i < numbers.length; i++) {
      if (numbers[i] != i + 1) return 'minutages : numérotation inattendue';
    }
    for (var i = 1; i < t.length; i++) {
      if (t[i].start < t[i - 1].start) return 'minutages : ordre inattendu';
    }
    return null;
  }

  /// Forme compacte enregistrée avec le fichier : [[verset, début, fin]…].
  static String encode(List<VerseTiming> t) => jsonEncode([
    for (final x in t) [x.ayah, x.start, x.end],
  ]);

  static List<VerseTiming> decode(String s) => [
    for (final e in jsonDecode(s) as List)
      (ayah: e[0] as int, start: e[1] as int, end: e[2] as int),
  ];

  static final _cache = <String, List<VerseTiming>>{};

  static final _assets = <String, Future<Map<String, dynamic>>>{};

  /// Minutages livrés avec l'app pour [r] ([Reciter.timingAsset]).
  static Future<List<VerseTiming>> fromAsset(Reciter r, int sura) async {
    final all = await (_assets[r.id] ??= rootBundle
        .loadString(r.timingAsset!)
        .then((s) => jsonDecode(s) as Map<String, dynamic>));
    final t = all['$sura'];
    if (t == null) throw FormatException('minutages : sourate $sura absente');
    return decode(jsonEncode(t));
  }

  /// Minutages lus en ligne (web) ou livrés avec l'app, gardés en mémoire.
  static Future<List<VerseTiming>> fetch(Reciter r, int sura) async {
    final key = '${r.id}:$sura';
    final cached = _cache[key];
    if (cached != null) return cached;
    if (r.timingAsset != null) return _cache[key] = await fromAsset(r, sura);
    final res = await http
        .get(apiUrl(r.timingRead!, sura))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw FormatException('minutages : HTTP ${res.statusCode}');
    }
    return _cache[key] = parseApi(utf8.decode(res.bodyBytes));
  }

  /// Portion du fichier à jouer pour le verset [verse] : du début du verset
  /// à sa fin. [withIntro] : pour le premier verset, on garde aussi ce qui
  /// précède (isti'adha, basmala). Fin null = jusqu'au bout du fichier.
  static (Duration, Duration?) clip(
    List<VerseTiming> t,
    int verse, {
    bool withIntro = false,
  }) {
    final x = t.firstWhere((e) => e.ayah == verse);
    final start = withIntro && verse == 1 ? 0 : x.start;
    return (
      Duration(milliseconds: start),
      x.end > x.start ? Duration(milliseconds: x.end) : null,
    );
  }
}
