import 'package:flutter/services.dart';

import 'divisions.dart';

/// Noms arabes des sourates, lus tels quels dans les métadonnées Tanzil
/// (attribut `name` de assets/quran/tanzil/quran-data.xml).
abstract final class SuraNames {
  static List<String> _names = const [];

  static Future<void> load({AssetBundle? bundle}) async {
    final xml = await (bundle ?? rootBundle).loadString(
      QuranDivisions.tanzilMetadataAsset,
    );
    _names = parse(xml);
  }

  static List<String> parse(String xml) => [
    for (final m in RegExp(
      r'<sura index="\d+" ayas="\d+" start="\d+" name="([^"]+)"',
    ).allMatches(xml))
      m.group(1)!,
  ];
}

/// Nom de la sourate [sura] (1 à 114), ou son numéro si les noms ne sont
/// pas chargés. Une marque LRM suit le nom pour que le numéro et la
/// ponctuation qui suivent restent à leur place dans une phrase française.
String suraName(int sura) => sura >= 1 && sura <= SuraNames._names.length
    ? '${SuraNames._names[sura - 1]}‎'
    : '$sura';
