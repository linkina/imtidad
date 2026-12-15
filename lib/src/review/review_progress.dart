import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_repository.dart';

/// Position d'un testeur dans la vérification d'une riwaya.
@immutable
class ReviewPosition {
  const ReviewPosition(this.sura, this.verse);
  final int sura;
  final int verse;
}

/// Suivi de la vérification du texte par un testeur, gardé sur le téléphone :
/// sourates validées et dernier verset atteint, pour chaque riwaya.
class ReviewProgress extends ChangeNotifier {
  ReviewProgress(this._prefs);

  final SharedPreferences _prefs;

  static Future<ReviewProgress> open() async =>
      ReviewProgress(await SharedPreferences.getInstance());

  static const _nameKey = 'review.testerName';

  /// Prénom du testeur, demandé à la première validation.
  String? get testerName => _prefs.getString(_nameKey);

  Future<void> setTesterName(String name) async {
    await _prefs.setString(_nameKey, name.trim());
    notifyListeners();
  }

  static const _testerKey = 'review.isTester';

  /// Accès à la partie testeur : admin, ou code testeur saisi. Gardé sur le
  /// téléphone pour rester visible hors ligne ; revérifié au démarrage.
  bool get isTester => _prefs.getBool(_testerKey) ?? false;

  Future<void> setTester(bool value) async {
    if (value == isTester) return;
    await _prefs.setBool(_testerKey, value);
    notifyListeners();
  }

  String _validatedKey(Riwaya r) => 'review.${r.name}.validated';
  String _positionKey(Riwaya r) => 'review.${r.name}.position';

  Set<int> validated(Riwaya r) =>
      (_prefs.getStringList(_validatedKey(r)) ?? const [])
          .map(int.parse)
          .toSet();

  bool isValidated(Riwaya r, int sura) => validated(r).contains(sura);

  Future<void> setValidated(Riwaya r, int sura, bool value) async {
    final set = validated(r);
    value ? set.add(sura) : set.remove(sura);
    final list = set.toList()..sort();
    await _prefs.setStringList(_validatedKey(r), [for (final s in list) '$s']);
    notifyListeners();
  }

  ReviewPosition? position(Riwaya r) {
    final raw = _prefs.getString(_positionKey(r));
    if (raw == null) return null;
    final parts = raw.split(':');
    return ReviewPosition(int.parse(parts[0]), int.parse(parts[1]));
  }

  Future<void> setPosition(Riwaya r, int sura, int verse) async {
    await _prefs.setString(_positionKey(r), '$sura:$verse');
    notifyListeners();
  }
}

/// Instance partagée, ouverte au démarrage de l'app.
late ReviewProgress reviewProgress;
