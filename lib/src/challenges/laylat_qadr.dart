import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../ramadan/ramadan_wird.dart' show ramadanPeriod;
import '../siyam/siyam_store.dart' show hijriOf;
import 'challenges.dart' show ChallengeProgress, morningHour;

/// Ce que l'on coche pour une des dix dernières nuits de Ramadan.
enum QadrDeed { qiyam, quran, dhikr }

/// Nuit des dix dernières nuits de Ramadan.
class QadrNight {
  const QadrNight(this.hYear, this.night, this.last);

  /// Année hégirienne.
  final int hYear;

  /// Numéro de la nuit (21 à 29 ou 30).
  final int night;

  /// Dernière nuit du mois (29 ou 30).
  final int last;

  int get total => last - 20;
}

/// Nuit en cours, ou celle qui vient dans la journée, pendant les dix
/// dernières nuits de Ramadan, ou null en dehors. La nuit N commence le
/// soir du jour N-1 : de jour, c'est donc la nuit à venir ; après minuit,
/// c'est encore la nuit commencée la veille.
QadrNight? qadrNight(DateTime now, int hijriAdjust) {
  final base = DateTime(now.year, now.month, now.day);
  final ref = now.hour < morningHour
      ? base
      : DateTime(base.year, base.month, base.day + 1);
  final h = hijriOf(ref, hijriAdjust);
  if (h.hMonth != 9 || h.hDay < 21) return null;
  final period = ramadanPeriod(ref, hijriAdjust);
  final last = period == null
      ? 30
      : period.end.difference(period.start).inDays + 1;
  return QadrNight(h.hYear, h.hDay, last);
}

/// Du'a des dix dernières nuits : seule exception à la règle du dépôt
/// (aucun dhikr tapé ici), validée par la propriétaire du projet le
/// 13 déc. 2026. Texte de Tirmidhi n° 3513, d'après Aïcha, sans le mot
/// « كريم » que la narration n'établit pas. Voir README.
const qadrDua = 'اللهم إنك عفو تحب العفو فاعف عني';

/// Nuits impaires, mises en avant dans l'écran du défi.
bool qadrOdd(int night) => night.isOdd;

/// Ce qui a été coché pour chaque nuit, par année hégirienne.
class QadrStore extends ChangeNotifier {
  QadrStore._(this._db, this._nights);

  final Database _db;
  final Map<String, Set<QadrDeed>> _nights;

  static final _store = stringMapStoreFactory.store('qadr_nights');

  static Future<QadrStore> open(Database db) async {
    final nights = <String, Set<QadrDeed>>{};
    for (final r in await _store.find(db)) {
      final list = r.value['deeds'];
      nights[r.key] = {
        if (list is List)
          for (final d in list) ...QadrDeed.values.where((q) => q.name == d),
      };
    }
    return QadrStore._(db, nights);
  }

  static String _key(int hYear, int night) => '$hYear-$night';

  Set<QadrDeed> deeds(int hYear, int night) =>
      Set.unmodifiable(_nights[_key(hYear, night)] ?? const <QadrDeed>{});

  Future<void> set(int hYear, int night, QadrDeed deed, bool done) async {
    final key = _key(hYear, night);
    final deeds = {...?_nights[key]};
    if (done) {
      deeds.add(deed);
    } else {
      deeds.remove(deed);
    }
    _nights[key] = deeds;
    await _store.record(key).put(_db, {
      'deeds': [for (final d in deeds) d.name],
    });
    notifyListeners();
  }

  /// Efface les nuits des Ramadans que [toCome] dit encore à venir (cochées
  /// pendant l'ancien mode test).
  Future<void> clearYearsToCome(bool Function(int hYear) toCome) async {
    final keys = [
      for (final k in _nights.keys)
        if (toCome(int.parse(k.split('-').first))) k,
    ];
    if (keys.isEmpty) return;
    for (final k in keys) {
      _nights.remove(k);
      await _store.record(k).delete(_db);
    }
    notifyListeners();
  }

  /// Nuits de l'année [hYear] avec au moins une case cochée.
  int nightsDone(int hYear) => [
    for (var n = 21; n <= 30; n++)
      if (_nights[_key(hYear, n)]?.isNotEmpty ?? false) n,
  ].length;

  /// Avancement du défi : nuits avec au moins une case cochée.
  ChallengeProgress progress(QadrNight now) =>
      ChallengeProgress(nightsDone(now.hYear).clamp(0, now.total), now.total);
}

late QadrStore qadrStore;
