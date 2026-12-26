import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../legal/legal_links.dart';
import 'share.dart' show appStoreUrl;

/// Demande d'avis dans l'app (Play In-App Review de Google, StoreKit
/// d'Apple), par le canal défini dans InAppReview.kt et AppDelegate.swift : après une khatma terminée, et après
/// [daysNeeded] jours actifs au total (choix de Sarah).
///
/// Ni Google ni Apple ne disent si la personne a donné un avis. On évite donc
/// d'insister : [cooldown] entre deux demandes, et plus aucune après un
/// appui sur « Noter l'app ». Google interdit de poser une question avant
/// sa fenêtre, ou de l'ouvrir depuis un bouton.
class AppReview {
  AppReview({
    MethodChannel? channel,
    bool? supported,
    Future<bool> Function(String url)? open,
  }) : _channel = channel ?? const MethodChannel('imtidad/review'),
       _open = open ?? openLink,
       _supported =
           supported ??
           (!kIsWeb &&
               (defaultTargetPlatform == TargetPlatform.android ||
                   defaultTargetPlatform == TargetPlatform.iOS));

  final MethodChannel _channel;
  final Future<bool> Function(String url) _open;
  final bool _supported;

  /// Jours actifs (« Mon avancement ») avant la demande.
  static const daysNeeded = 30;

  /// Temps minimum entre deux demandes (environ 4 mois).
  static const cooldown = Duration(days: 120);

  static const _ratedKey = 'review.rated';
  static const _askedAtKey = 'review.askedAt';
  static const _daysAskedKey = 'review.daysAsked';
  static const _khatmasKey = 'review.khatmas';

  bool _asking = false;

  /// À l'ouverture de l'app : demande un avis si c'est le bon moment.
  /// [khatmas] : khatmas terminées en tout ; [activeDays] : jours actifs.
  Future<void> maybeAsk({
    required int khatmas,
    required int activeDays,
    DateTime? now,
  }) async {
    if (!_supported || _asking) return;
    _asking = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_ratedKey) ?? false) return;
      final at = now ?? DateTime.now();
      final known = prefs.getInt(_khatmasKey);
      // Première fois : les khatmas déjà finies ne sont pas « récentes ».
      final khatmaDone = known != null && khatmas > known;
      if (known != khatmas) await prefs.setInt(_khatmasKey, khatmas);

      final asked = DateTime.tryParse(prefs.getString(_askedAtKey) ?? '');
      if (asked != null && at.difference(asked) < cooldown) return;
      final daysDone =
          activeDays >= daysNeeded && !(prefs.getBool(_daysAskedKey) ?? false);
      if (!khatmaDone && !daysDone) return;

      try {
        await _channel.invokeMethod<void>('ask');
      } catch (_) {
        // Pas installée depuis le Play Store, pas de réseau : on
        // redemandera à une prochaine ouverture.
        if (khatmaDone) await prefs.setInt(_khatmasKey, known);
        return;
      }
      await prefs.setString(_askedAtKey, at.toIso8601String());
      // Une seule demande pour les 30 jours, même si c'est une khatma qui
      // l'a déclenchée.
      if (activeDays >= daysNeeded) await prefs.setBool(_daysAskedKey, true);
    } finally {
      _asking = false;
    }
  }

  /// « Noter l'app » : ouvre la page du magasin, et on ne demande plus.
  Future<void> openStore() async {
    final url = appStoreUrl;
    if (url == null || !await _open(url)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ratedKey, true);
  }
}

final appReview = AppReview();
