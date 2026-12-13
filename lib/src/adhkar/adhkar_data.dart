import 'dart:convert';

import 'package:flutter/services.dart';

import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';

/// Police des adhkar qui ne sont pas des versets.
const dhikrFontFamily = 'Amiri';

/// Moment des adhkar.
enum AdhkarMoment { morning, evening }

/// Un dhikr de la base ouverte Morning-And-Evening-Adhkar-DB (licence MIT).
///
/// Les textes sont recopiés tels quels depuis la base, sans aucune
/// retouche. Les adhkar qui sont des versets ont une référence [quran] :
/// leur texte arabe vient alors du document officiel du Complexe Roi Fahd.
class Dhikr {
  Dhikr.fromJson(Map<String, Object?> j)
    : id = j['id']! as int,
      type = j['type']! as int,
      count = j['count']! as int,
      ar = j['ar']! as String,
      en = j['en']! as String,
      translit = j['translit']! as String,
      countAr = j['count_ar']! as String,
      countEn = j['count_en']! as String,
      fadlAr = j['fadl_ar']! as String,
      fadlEn = j['fadl_en']! as String,
      sourceAr = j['source_ar']! as String,
      sourceEn = j['source_en']! as String,
      introAr = j['intro_ar'] as String?,
      quran = j['quran'] == null
          ? null
          : QuranRef.fromJson(j['quran']! as Map<String, Object?>),
      mineId = null;

  /// Dhikr écrit par l'utilisateur (« Mes adkar »), ajouté à la fin d'une
  /// séance. [text] et [fadl] sont ceux qu'il a saisis dans l'app.
  Dhikr.mine({
    required String id,
    required String text,
    required this.count,
    required AdhkarMoment moment,
    String fadl = '',
  }) : mineId = id,
       id = -1,
       type = moment == AdhkarMoment.morning ? 1 : 2,
       ar = text,
       en = '',
       translit = '',
       countAr = '',
       countEn = '',
       fadlAr = fadl,
       fadlEn = fadl,
       sourceAr = '',
       sourceEn = '',
       introAr = null,
       quran = null;

  final int id;

  /// 0 : matin et soir, 1 : matin seulement, 2 : soir seulement.
  final int type;
  final int count;
  final String ar, en, translit;
  final String countAr, countEn;
  final String fadlAr, fadlEn;
  final String sourceAr, sourceEn;

  /// Formule d'introduction (isti'adha) avant les versets.
  final String? introAr;
  final QuranRef? quran;

  /// Identifiant dans « Mes adkar » pour un dhikr écrit par l'utilisateur.
  final String? mineId;

  /// Écrit par l'utilisateur, pas dans la base vérifiée.
  bool get mine => mineId != null;

  bool forMoment(AdhkarMoment m) =>
      type == 0 || (type == 1) == (m == AdhkarMoment.morning);

  /// Clé stable pour les favoris et l'avancement.
  String get key => mineId != null ? 'mine:$mineId' : 'me:$id';
}

/// Versets d'un dhikr, selon la riwaya (la numérotation diffère en Warsh).
class QuranRef {
  QuranRef.fromJson(Map<String, Object?> j)
    : sura = j['sura']! as int,
      hafs = _range(j['hafs']),
      warsh = _range(j['warsh']);

  static (int, int)? _range(Object? v) {
    if (v == null) return null;
    final l = (v as List).cast<int>();
    return (l[0], l[1]);
  }

  final int sura;
  final (int, int)? hafs, warsh;

  /// Paragraphes officiels : la basmala quand toute la sourate est lue,
  /// puis les versets avec leur numéro de fin.
  List<String> paragraphs(QuranText text, Riwaya riwaya) {
    final s = text.suras[sura - 1];
    final range = riwaya == Riwaya.hafs ? hafs : warsh;
    final verses = range == null
        ? s.verses
        : s.verses.where((v) => v.number >= range.$1 && v.number <= range.$2);
    return [
      if (range == null && s.headers.length > 1) s.headers[1],
      verses.map((v) => '${v.text}${v.endMarker}').join(' '),
    ];
  }
}

class AdhkarData {
  AdhkarData(this.items, this.source);

  final List<Dhikr> items;
  final String source;

  /// Adkar de l'utilisateur ajoutés à la fin d'une séance (fournis par le
  /// store des adhkar).
  static List<Dhikr> Function(AdhkarMoment m)? mineFor;

  /// Adkar de la séance [m] : ceux de la base, puis ceux de l'utilisateur.
  List<Dhikr> forMoment(AdhkarMoment m) => [
    ...items.where((d) => d.forMoment(m)),
    ...?mineFor?.call(m),
  ];

  Dhikr? byKey(String key) {
    for (final d in items) {
      if (d.key == key) return d;
    }
    return null;
  }

  static AdhkarData parse(String json) {
    final j = jsonDecode(json) as Map<String, Object?>;
    return AdhkarData([
      for (final i in j['items']! as List)
        Dhikr.fromJson((i as Map).cast<String, Object?>()),
    ], j['source']! as String);
  }

  static Future<AdhkarData>? _loaded;

  static Future<AdhkarData> load([AssetBundle? bundle]) =>
      _loaded ??= (bundle ?? rootBundle)
          .loadString('assets/adhkar/morning_evening.json')
          .then(parse);
}
