import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../quran/quran_repository.dart';
import '../review/review_progress.dart';
import 'firebase_boot.dart';

/// Envoi du suivi des vérifications vers Firestore (collection `testers`),
/// et lecture du tableau admin. Connexion anonyme : aucune donnée personnelle
/// à part le prénom choisi par le testeur.
class ReviewSync {
  ReviewSync._(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// null si Firebase est injoignable (pas de réseau au démarrage…).
  static ReviewSync? instance;

  static Future<void> start(ReviewProgress progress) async {
    if (!await FirebaseBoot.ensure()) return;
    try {
      final sync = ReviewSync._(
        FirebaseAuth.instance,
        FirebaseFirestore.instance,
      );
      instance = sync;
      progress.addListener(() => sync.push(progress));
      // Au démarrage puis à chaque changement de compte (connexion Google,
      // suppression du compte…).
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) unawaited(sync.refreshAccess(progress));
      });
    } catch (e) {
      debugPrint('Firebase indisponible : $e');
    }
  }

  String get uid => _auth.currentUser!.uid;

  Future<void> push(ReviewProgress progress) async {
    final name = progress.testerName;
    if (name == null || !progress.isTester) return;
    final data = <String, Object?>{
      'name': name,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    for (final r in Riwaya.values) {
      final pos = progress.position(r);
      data[r.name] = {
        'validated': (progress.validated(r).toList()..sort()),
        'position': pos == null ? null : '${pos.sura}:${pos.verse}',
      };
    }
    try {
      await _db.collection('testers').doc(uid).set(data);
    } catch (e) {
      debugPrint('Envoi impossible (sera refait au prochain changement) : $e');
    }
  }

  Future<bool> isAdmin() async {
    try {
      return (await _db.collection('admins').doc(uid).get()).exists;
    } catch (_) {
      return false;
    }
  }

  /// Revérifie l'accès testeur (admin ou fiche `reviewers`). Hors ligne,
  /// on garde la dernière réponse connue.
  Future<void> refreshAccess(ReviewProgress progress) async {
    try {
      if (await isAdmin()) return await progress.setTester(true);
      final doc = await _db.collection('reviewers').doc(uid).get();
      await progress.setTester(doc.exists);
    } catch (e) {
      debugPrint('Accès testeur non vérifié : $e');
    }
  }

  /// Devenir testeur avec le code donné par l'admin. Renvoie false si le
  /// code est faux (ou s'il n'y a pas de réseau).
  Future<bool> redeemTesterCode(ReviewProgress progress, String code) async {
    try {
      await _db.collection('reviewers').doc(uid).set({
        'code': code.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      await progress.setTester(true);
      return true;
    } catch (e) {
      debugPrint('Code testeur refusé : $e');
      return false;
    }
  }

  /// Code testeur actuel (lisible par l'admin seulement).
  Future<String?> testerCode() async {
    final doc = await _db.collection('config').doc('testerCode').get();
    return doc.data()?['code'] as String?;
  }

  Future<void> setTesterCode(String code) =>
      _db.collection('config').doc('testerCode').set({'code': code.trim()});

  Future<List<TesterSummary>> testers() async {
    final snap = await _db.collection('testers').get();
    return [for (final d in snap.docs) TesterSummary.fromMap(d.data())];
  }
}

class TesterSummary {
  TesterSummary(this.name, this.validated, this.position);

  final String name;
  final Map<Riwaya, Set<int>> validated;
  final Map<Riwaya, String?> position;

  factory TesterSummary.fromMap(Map<String, dynamic> m) {
    final validated = <Riwaya, Set<int>>{};
    final position = <Riwaya, String?>{};
    for (final r in Riwaya.values) {
      final part = (m[r.name] as Map?) ?? const {};
      validated[r] = ((part['validated'] as List?) ?? const [])
          .map((e) => (e as num).toInt())
          .toSet();
      position[r] = part['position'] as String?;
    }
    return TesterSummary((m['name'] as String?) ?? '?', validated, position);
  }
}
