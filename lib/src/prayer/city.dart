import 'dart:convert';

import 'package:flutter/services.dart';

/// Une ville (ou une position GPS) pour les heures de prière.
class City {
  const City({
    required this.name,
    this.nameAr = '',
    required this.country,
    required this.latitude,
    required this.longitude,
    required this.timezone,
  });

  final String name;
  final String nameAr;

  /// Code pays ISO (MA, FR, SA…), qui sert à choisir la méthode de calcul.
  final String country;
  final double latitude;
  final double longitude;

  /// Fuseau horaire IANA (Africa/Casablanca…).
  final String timezone;

  String label(String lang) =>
      lang == 'ar' && nameAr.isNotEmpty ? nameAr : name;

  City withArabicName(String nameAr) => City(
    name: name,
    nameAr: nameAr,
    country: country,
    latitude: latitude,
    longitude: longitude,
    timezone: timezone,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'nameAr': nameAr,
    'country': country,
    'lat': latitude,
    'lon': longitude,
    'tz': timezone,
  };

  static City fromJson(Map<String, Object?> m) => City(
    name: m['name']! as String,
    nameAr: (m['nameAr'] as String?) ?? '',
    country: m['country']! as String,
    latitude: (m['lat']! as num).toDouble(),
    longitude: (m['lon']! as num).toDouble(),
    timezone: m['tz']! as String,
  );
}

/// Liste des villes intégrée à l'app (GeoNames, CC BY 4.0).
class CityDatabase {
  CityDatabase(this.cities);

  final List<City> cities;

  static const asset = 'assets/geo/cities.json';
  static Future<CityDatabase>? _loaded;

  static Future<CityDatabase> load({AssetBundle? bundle}) =>
      _loaded ??= () async {
        final json = await (bundle ?? rootBundle).loadString(asset);
        return parse(json);
      }();

  static CityDatabase parse(String json) {
    final data = jsonDecode(json) as Map<String, Object?>;
    return CityDatabase([
      for (final c in data['cities']! as List)
        City(
          name: c[0] as String,
          nameAr: c[1] as String,
          country: c[2] as String,
          latitude: (c[3] as num).toDouble(),
          longitude: (c[4] as num).toDouble(),
          timezone: c[5] as String,
        ),
    ]);
  }

  /// Villes dont le nom (latin ou arabe) commence par [query] ou le
  /// contient, les plus peuplées d'abord.
  List<City> search(String query, {int limit = 50}) {
    final q = _fold(query.trim());
    // Sans recherche : les villes du Maroc d'abord, puis les plus peuplées.
    if (q.isEmpty) {
      return [
        ...cities.where((c) => c.country == 'MA'),
        ...cities.where((c) => c.country != 'MA'),
      ].take(limit).toList();
    }
    final starts = <City>[], contains = <City>[];
    for (final c in cities) {
      final a = _fold(c.name), b = _fold(c.nameAr);
      if (a.startsWith(q) || b.startsWith(q)) {
        starts.add(c);
      } else if (a.contains(q) || b.contains(q)) {
        contains.add(c);
      }
      if (starts.length >= limit) break;
    }
    return [...starts, ...contains].take(limit).toList();
  }

  /// Nom arabe d'une ville enregistrée, ou "" s'il n'est pas connu.
  String arabicNameOf(City city) {
    final same = CityDatabase([
      ...cities.where((c) => c.name == city.name && c.country == city.country),
    ]);
    return same.nearest(city.latitude, city.longitude)?.nameAr ?? '';
  }

  /// Ville la plus proche d'une position (pour nommer une position GPS).
  City? nearest(double lat, double lon) {
    City? best;
    var bestD = double.infinity;
    for (final c in cities) {
      final dLat = c.latitude - lat, dLon = c.longitude - lon;
      final d = dLat * dLat + dLon * dLon;
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }

  static String _fold(String s) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy';
    final out = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      out.write(i >= 0 ? to[i] : ch);
    }
    var r = out.toString().replaceAll(RegExp('[\'’ -]'), '');
    // L'article arabe est souvent omis ou ajouté (الرباط / رباط).
    if (r.startsWith('ال')) r = r.substring(2);
    return r;
  }
}
