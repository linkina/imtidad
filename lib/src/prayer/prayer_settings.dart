import 'dart:convert';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'city.dart';

/// Les cinq prières (et le lever du soleil, affiché sans notification).
enum PrayerName { fajr, sunrise, dhuhr, asr, maghrib, isha }

/// Méthode officielle par pays, sinon la Ligue islamique mondiale.
CalculationMethod methodForCountry(String country) => switch (country) {
  'MA' => CalculationMethod.morocco,
  'SA' => CalculationMethod.ummAlQura,
  'TR' => CalculationMethod.turkiye,
  'US' || 'CA' => CalculationMethod.northAmerica,
  'DZ' => CalculationMethod.algerian,
  'TN' => CalculationMethod.tunisia,
  'EG' || 'SD' || 'LY' => CalculationMethod.egyptian,
  'FR' => CalculationMethod.france,
  'AE' => CalculationMethod.dubai,
  'QA' => CalculationMethod.qatar,
  'KW' => CalculationMethod.kuwait,
  'BH' || 'OM' => CalculationMethod.gulfRegion,
  'JO' => CalculationMethod.jordan,
  'PK' || 'IN' || 'BD' || 'AF' => CalculationMethod.karachi,
  'ID' => CalculationMethod.indonesian,
  'SG' || 'MY' || 'BN' => CalculationMethod.singapore,
  'RU' => CalculationMethod.russia,
  'PT' => CalculationMethod.portugal,
  'IR' => CalculationMethod.tehran,
  _ => CalculationMethod.muslimWorldLeague,
};

/// Méthodes proposées dans les réglages.
const selectableMethods = [
  CalculationMethod.morocco,
  CalculationMethod.muslimWorldLeague,
  CalculationMethod.ummAlQura,
  CalculationMethod.egyptian,
  CalculationMethod.algerian,
  CalculationMethod.tunisia,
  CalculationMethod.france,
  CalculationMethod.turkiye,
  CalculationMethod.northAmerica,
  CalculationMethod.karachi,
  CalculationMethod.dubai,
  CalculationMethod.qatar,
  CalculationMethod.kuwait,
  CalculationMethod.gulfRegion,
  CalculationMethod.jordan,
  CalculationMethod.singapore,
  CalculationMethod.indonesian,
  CalculationMethod.russia,
  CalculationMethod.portugal,
  CalculationMethod.moonsightingCommittee,
];

CalculationParameters parametersFor(CalculationMethod m) => switch (m) {
  CalculationMethod.algerian => CalculationMethodParameters.algerian(),
  CalculationMethod.dubai => CalculationMethodParameters.dubai(),
  CalculationMethod.egyptian => CalculationMethodParameters.egyptian(),
  CalculationMethod.france => CalculationMethodParameters.france(),
  CalculationMethod.gulfRegion => CalculationMethodParameters.gulfRegion(),
  CalculationMethod.indonesian => CalculationMethodParameters.indonesian(),
  CalculationMethod.jafari => CalculationMethodParameters.jafari(),
  CalculationMethod.jordan => CalculationMethodParameters.jordan(),
  CalculationMethod.karachi => CalculationMethodParameters.karachi(),
  CalculationMethod.kuwait => CalculationMethodParameters.kuwait(),
  CalculationMethod.moonsightingCommittee =>
    CalculationMethodParameters.moonsightingCommittee(),
  CalculationMethod.morocco => CalculationMethodParameters.morocco(),
  CalculationMethod.muslimWorldLeague =>
    CalculationMethodParameters.muslimWorldLeague(),
  CalculationMethod.northAmerica => CalculationMethodParameters.northAmerica(),
  CalculationMethod.other => CalculationMethodParameters.other(),
  CalculationMethod.portugal => CalculationMethodParameters.portugal(),
  CalculationMethod.qatar => CalculationMethodParameters.qatar(),
  CalculationMethod.russia => CalculationMethodParameters.russia(),
  CalculationMethod.singapore => CalculationMethodParameters.singapore(),
  CalculationMethod.tehran => CalculationMethodParameters.tehran(),
  CalculationMethod.tunisia => CalculationMethodParameters.tunisia(),
  CalculationMethod.turkiye => CalculationMethodParameters.turkiye(),
  CalculationMethod.ummAlQura => CalculationMethodParameters.ummAlQura(),
};

/// Réglages des prières : ville, méthode, madhab, ajustements, notifications.
class PrayerSettings extends ChangeNotifier {
  PrayerSettings(this._prefs);

  final SharedPreferences _prefs;

  static Future<PrayerSettings> open() async =>
      PrayerSettings(await SharedPreferences.getInstance());

  static const _cityKey = 'prayer.city';
  static const _methodKey = 'prayer.method';
  static const _madhabKey = 'prayer.madhab';

  City? get city {
    final s = _prefs.getString(_cityKey);
    return s == null
        ? null
        : City.fromJson(jsonDecode(s) as Map<String, Object?>);
  }

  Future<void> setCity(City c) async {
    await _prefs.setString(_cityKey, jsonEncode(c.toJson()));
    notifyListeners();
  }

  /// Méthode choisie à la main, ou null pour celle du pays.
  CalculationMethod? get chosenMethod => CalculationMethod.values
      .where((m) => m.name == _prefs.getString(_methodKey))
      .firstOrNull;

  CalculationMethod get method =>
      chosenMethod ?? methodForCountry(city?.country ?? '');

  Future<void> setMethod(CalculationMethod? m) async {
    m == null
        ? await _prefs.remove(_methodKey)
        : await _prefs.setString(_methodKey, m.name);
    notifyListeners();
  }

  Madhab get madhab =>
      _prefs.getString(_madhabKey) == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

  Future<void> setMadhab(Madhab m) async {
    await _prefs.setString(_madhabKey, m.name);
    notifyListeners();
  }

  /// Ajustement manuel en minutes (−30 à +30).
  int adjustment(PrayerName p) => _prefs.getInt('prayer.adjust.${p.name}') ?? 0;

  Future<void> setAdjustment(PrayerName p, int minutes) async {
    await _prefs.setInt('prayer.adjust.${p.name}', minutes.clamp(-30, 30));
    notifyListeners();
  }

  /// Notification à l'heure de la prière (activée par défaut, sauf lever).
  bool notifies(PrayerName p) =>
      p != PrayerName.sunrise &&
      (_prefs.getBool('prayer.notify.${p.name}') ?? true);

  Future<void> setNotifies(PrayerName p, bool on) async {
    await _prefs.setBool('prayer.notify.${p.name}', on);
    notifyListeners();
  }
}

late PrayerSettings prayerSettings;
