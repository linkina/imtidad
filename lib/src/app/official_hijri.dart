import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase/firebase_boot.dart';

/// Niveau 2 du calendrier hégirien : début officiel de certains mois
/// (Ramadan, Shawwal, Dhul-Hijja…) annoncé par chaque pays.
///
/// Les dates sont tenues à la main dans le document Firestore `config/hijri`,
/// d'après les annonces officielles (onglet « Date hégirienne » de l'écran
/// Admin). Sans date officielle pour le pays, l'app garde le calendrier
/// calculé. Le décalage manuel des réglages s'ajoute dans tous les cas.
///
/// Format du document (voir docs/hijri-officiel.md) :
///
/// ```
/// format: 1
/// countries:
///   MA:
///     "AAAA-MM": "AAAA-MM-JJ"   // mois hégirien → 1er jour (grégorien)
/// ```
class OfficialHijri extends ChangeNotifier {
  OfficialHijri();

  static const cacheKey = 'hijri.official';
  static const format = 1;

  /// Un mois hégirien a 29 ou 30 jours : une date officielle ne vaut que
  /// pour les 30 jours qui suivent son début.
  static const maxMonthLength = 30;

  /// Pays de l'utilisateur (code ISO, ex. « MA »), d'après la ville choisie.
  String? Function() countryOf = () => null;

  /// Pays → liste des débuts de mois, triés par date.
  Map<String, List<OfficialMonth>> _byCountry = const {};

  bool get isEmpty => _byCountry.isEmpty;

  /// Débuts de mois connus pour [country], triés par date.
  List<OfficialMonth> monthsFor(String country) =>
      _byCountry[country] ?? const [];

  /// Remplace les dates connues par celles de [data] (contenu du document).
  /// Les entrées mal formées sont ignorées. Renvoie false si [data] n'a pas
  /// un format que cette version de l'app sait lire.
  bool apply(Map<String, Object?> data) {
    final parsed = parse(data);
    if (parsed == null) return false;
    _byCountry = parsed;
    notifyListeners();
    return true;
  }

  /// Date hégirienne officielle de [day] dans le pays de l'utilisateur, ou
  /// null si aucune date officielle ne couvre ce jour.
  HijriCalendar? lookup(DateTime day) {
    final country = countryOf();
    if (country == null || country.isEmpty) return null;
    return lookupIn(country, day);
  }

  HijriCalendar? lookupIn(String country, DateTime day) {
    final months = _byCountry[country];
    if (months == null || months.isEmpty) return null;
    final d = DateTime.utc(day.year, day.month, day.day);
    OfficialMonth? found;
    for (final m in months) {
      if (m.start.isAfter(d)) break;
      found = m;
    }
    if (found == null) return null;
    final offset = d.difference(found.start).inDays;
    if (offset >= maxMonthLength) return _continued(found, d);
    return HijriCalendar()
      ..hYear = found.hYear
      ..hMonth = found.hMonth
      ..hDay = offset + 1
      ..wkDay = day.weekday;
  }

  /// Suite du calendrier quand le mois après [last] n'est pas encore
  /// annoncé : un mois n'a jamais plus de 30 jours, le suivant commence donc
  /// au plus tard le 31e. On garde le calendrier calculé, décalé pour
  /// s'enchaîner sans sauter ni répéter un jour. null si le calcul est trop
  /// loin de la date officielle (saisie erronée).
  static HijriCalendar? _continued(OfficialMonth last, DateTime d) {
    final start = last.start.add(const Duration(days: maxMonthLength));
    final next = last.next;
    for (final shift in const [0, -1, 1, -2, 2, -3, 3]) {
      final h = _computed(start, shift);
      if (h.hDay == 1 && h.hMonth == next.month && h.hYear == next.year) {
        return _computed(d, shift)..wkDay = d.weekday;
      }
    }
    return null;
  }

  static HijriCalendar _computed(DateTime d, int shift) =>
      HijriCalendar.fromDate(DateTime(d.year, d.month, d.day + shift, 12));

  /// Charge les dates gardées sur le téléphone (sans réseau).
  void loadCache(SharedPreferences prefs) {
    final raw = prefs.getString(cacheKey);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw);
      if (data is Map<String, Object?>) apply(data);
    } catch (_) {
      // Cache illisible : on garde le calendrier calculé.
    }
  }

  /// Lit le document en ligne, l'applique et le garde sur le téléphone.
  /// Renvoie true si les dates ont changé.
  Future<bool> refresh(
    SharedPreferences prefs,
    Future<Map<String, Object?>?> Function() fetch,
  ) async {
    final data = await fetch();
    if (data == null) return false;
    final parsed = parse(data);
    if (parsed == null) return false;
    final encoded = jsonEncode(_toJson(parsed));
    if (encoded == prefs.getString(cacheKey)) return false;
    await prefs.setString(cacheKey, encoded);
    _byCountry = parsed;
    notifyListeners();
    return true;
  }

  /// Lecture du document lui-même, ou null (pas de réseau, pas de document…).
  static Future<Map<String, Object?>?> fetchFirestore() async {
    if (!await FirebaseBoot.ensure()) return null;
    try {
      final snap = await FirebaseFirestore.instance
          .doc('config/hijri')
          .get()
          .timeout(const Duration(seconds: 10));
      return snap.data();
    } catch (e) {
      debugPrint('Dates hégiriennes officielles indisponibles : $e');
      return null;
    }
  }

  /// Fixe pour tout le pays [country] le 1er jour d'un mois, ou le retire
  /// ([remove]). Réservé à l'admin (règles Firestore).
  static Future<void> save(
    String country,
    OfficialMonth month, {
    bool remove = false,
  }) async {
    if (!await FirebaseBoot.ensure()) {
      throw StateError('Firebase indisponible');
    }
    await FirebaseFirestore.instance.doc('config/hijri').set({
      'format': format,
      'countries': {
        country: {month.key: remove ? FieldValue.delete() : month.startLabel},
      },
    }, SetOptions(merge: true));
    await refreshOfficialHijri();
  }

  static final _monthKey = RegExp(r'^(\d{4})-(\d{2})$');
  static final _dateValue = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Lecture stricte du document. null si le format est inconnu.
  static Map<String, List<OfficialMonth>>? parse(Map<String, Object?> data) {
    final f = data['format'];
    if (f is! num || f.toInt() != format) return null;
    final countries = data['countries'];
    if (countries is! Map) return const {};
    final result = <String, List<OfficialMonth>>{};
    countries.forEach((country, months) {
      if (country is! String || !RegExp(r'^[A-Z]{2}$').hasMatch(country)) {
        return;
      }
      if (months is! Map) return;
      final list = <OfficialMonth>[];
      months.forEach((key, value) {
        if (key is! String || value is! String) return;
        final k = _monthKey.firstMatch(key);
        final v = _dateValue.firstMatch(value);
        if (k == null || v == null) return;
        final hYear = int.parse(k[1]!);
        final hMonth = int.parse(k[2]!);
        if (hMonth < 1 || hMonth > 12) return;
        final y = int.parse(v[1]!), m = int.parse(v[2]!), d = int.parse(v[3]!);
        final start = DateTime.utc(y, m, d);
        if (start.year != y || start.month != m || start.day != d) return;
        list.add(OfficialMonth(hYear, hMonth, start));
      });
      if (list.isEmpty) return;
      list.sort((a, b) => a.start.compareTo(b.start));
      result[country] = list;
    });
    return result;
  }

  static Map<String, Object?> _toJson(Map<String, List<OfficialMonth>> m) => {
    'format': format,
    'countries': {
      for (final e in m.entries)
        e.key: {for (final month in e.value) month.key: month.startLabel},
    },
  };
}

/// Début officiel d'un mois hégirien.
@immutable
class OfficialMonth {
  const OfficialMonth(this.hYear, this.hMonth, this.start);

  final int hYear;
  final int hMonth;

  /// Premier jour du mois (date grégorienne, à minuit UTC).
  final DateTime start;

  /// Année et mois hégiriens qui suivent.
  ({int year, int month}) get next => hMonth == 12
      ? (year: hYear + 1, month: 1)
      : (year: hYear, month: hMonth + 1);

  String get key => '$hYear-${hMonth.toString().padLeft(2, '0')}';

  String get startLabel =>
      '${start.year.toString().padLeft(4, '0')}-'
      '${start.month.toString().padLeft(2, '0')}-'
      '${start.day.toString().padLeft(2, '0')}';
}

/// Pays dont on suit les annonces, d'après celui de la ville ([code]) :
/// Laâyoune et Dakhla (code EH) suivent les annonces du Maroc.
String? hijriCountry(String? code) => code == 'EH' ? 'MA' : code;

/// Dates officielles en cours (vides tant que rien n'est chargé).
final officialHijri = OfficialHijri();

/// Met à jour les dates officielles depuis Firestore, sans bloquer l'app.
Future<void> refreshOfficialHijri() async {
  final prefs = await SharedPreferences.getInstance();
  await officialHijri.refresh(prefs, OfficialHijri.fetchFirestore);
}
