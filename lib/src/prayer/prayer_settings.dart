import 'dart:convert';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../reminders/sounds.dart';
import 'city.dart';
import 'prayer_notifications.dart';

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

  /// Une ville enregistrée avant que son nom arabe soit connu le reçoit ici,
  /// sans que l'utilisateur ait à la choisir de nouveau.
  Future<void> fillArabicCityName([CityDatabase? cities]) async {
    final saved = city;
    if (saved == null || saved.nameAr.isNotEmpty) return;
    final nameAr = (cities ?? await CityDatabase.load()).arabicNameOf(saved);
    // La ville a pu être changée pendant le chargement de la liste.
    if (nameAr.isEmpty || city?.name != saved.name) return;
    await setCity(saved.withArabicName(nameAr));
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

  /// Son de la notification d'une prière (adhan par défaut).
  PrayerSound sound(PrayerName p) {
    final s = PrayerSound.values.firstWhere(
      (x) => x.name == _prefs.getString('prayer.sound.${p.name}'),
      orElse: () => PrayerSound.adhan,
    );
    return prayerSounds.contains(s) ? s : PrayerSound.adhanShort;
  }

  /// Sons proposés. iOS coupe les sons de notification à 30 secondes :
  /// pas d'adhan complet sur iPhone.
  static List<PrayerSound> get prayerSounds => [
    for (final s in PrayerSound.values)
      if (s != PrayerSound.adhan || !PrayerNotifications.isIphone) s,
  ];

  Future<void> setSound(PrayerName p, PrayerSound sound) async {
    await _prefs.setString('prayer.sound.${p.name}', sound.name);
    notifyListeners();
  }

  /// Adhan choisi (fichier de res/raw).
  String get adhanVoice {
    final v = _prefs.getString('prayer.adhanVoice');
    return adhanVoices.any((x) => x.$1 == v) ? v! : adhanVoices.first.$1;
  }

  String get fajrVoice {
    final v = _prefs.getString('prayer.fajrVoice');
    return fajrVoices.any((x) => x.$1 == v) ? v! : fajrVoices.first.$1;
  }

  Future<void> setVoice({String? adhan, String? fajr}) async {
    if (adhan != null) await _prefs.setString('prayer.adhanVoice', adhan);
    if (fajr != null) await _prefs.setString('prayer.fajrVoice', fajr);
    notifyListeners();
  }

  /// Fichier joué pour la prière [p] (null : son du téléphone ou aucun).
  String? soundFile(PrayerName p) => switch (sound(p)) {
    PrayerSound.adhan => p == PrayerName.fajr ? fajrVoice : adhanVoice,
    PrayerSound.adhanShort =>
      '${p == PrayerName.fajr ? fajrVoice : adhanVoice}$shortSuffix',
    PrayerSound.bip => ReminderSound.bip.raw,
    _ => null,
  };

  /// Son des rappels d'une section (wird, adhkar, hifz, groups, fasting).
  ReminderSound reminderSound(String section) =>
      ReminderSound.values.firstWhere(
        (x) => x.name == _prefs.getString('reminder.sound.$section'),
        orElse: () => ReminderSound.cloche,
      );

  Future<void> setReminderSound(String section, ReminderSound s) async {
    await _prefs.setString('reminder.sound.$section', s.name);
    notifyListeners();
  }
}

late PrayerSettings prayerSettings;
