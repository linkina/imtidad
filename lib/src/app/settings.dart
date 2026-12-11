import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_repository.dart';

/// Réglages de l'utilisateur, gardés sur l'appareil.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  final SharedPreferences _prefs;

  static Future<AppSettings> open() async =>
      AppSettings(await SharedPreferences.getInstance());

  static const _localeKey = 'settings.locale';
  static const _riwayaKey = 'settings.riwaya';
  static const _hijriKey = 'settings.hijriAdjust';

  /// Code de langue choisi (ar, fr, en), ou null pour suivre le téléphone.
  String? get localeCode => _prefs.getString(_localeKey);

  Future<void> setLocaleCode(String? code) async {
    code == null
        ? await _prefs.remove(_localeKey)
        : await _prefs.setString(_localeKey, code);
    notifyListeners();
  }

  /// Riwaya choisie en haut de l'écran (Hafs par défaut).
  Riwaya get riwaya => Riwaya.values.firstWhere(
    (r) => r.name == _prefs.getString(_riwayaKey),
    orElse: () => Riwaya.hafs,
  );

  Future<void> setRiwaya(Riwaya r) async {
    await _prefs.setString(_riwayaKey, r.name);
    notifyListeners();
  }

  /// Décalage manuel de la date hégirienne (−2 à +2 jours).
  int get hijriAdjust => _prefs.getInt(_hijriKey) ?? 0;

  Future<void> setHijriAdjust(int days) async {
    await _prefs.setInt(_hijriKey, days.clamp(-2, 2));
    notifyListeners();
  }
}

/// Instance partagée, ouverte au démarrage.
late AppSettings appSettings;
