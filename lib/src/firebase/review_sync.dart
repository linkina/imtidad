import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../quran/quran_repository.dart';
import '../review/review_progress.dart';
import 'firebase_config.dart';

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
    // Version web : il faudra enregistrer une app web dans Firebase.
    // En attendant, le suivi reste local dans le navigateur.
    if (kIsWeb) return;
    try {
      await Firebase.initializeApp(options: imtidadFirebaseOptions);
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      final sync = ReviewSync._(auth, FirebaseFirestore.instance);
      instance = sync;
      progress.addListener(() => sync.push(progress));
    } catch (e) {
      debugPrint('Firebase indisponible : $e');
    }
  }

  String get uid => _auth.currentUser!.uid;

  Future<void> push(ReviewProgress progress) async {
    final name = progress.testerName;
    if (name == null) return;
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
