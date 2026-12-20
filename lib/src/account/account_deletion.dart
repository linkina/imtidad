import 'package:cloud_firestore/cloud_firestore.dart';

import '../backup/cloud_backup.dart';
import '../groups/firestore_group_backend.dart';
import '../groups/group_models.dart';

/// Efface les données en ligne d'un compte (Firestore), avant la suppression
/// du compte Firebase lui-même :
/// - quitte chaque cercle (la créatrice le confie au membre suivant, ou le
///   supprime si elle est seule), après avoir effacé ses parts des anciens
///   cercles (parts réparties) et ses résultats de quiz, qui portaient son
///   nom ;
/// - supprime ses questions en brouillon dans la banque de questions (les
///   questions validées restent dans la banque d'Imtidad) ;
/// - supprime sa fiche testeur et sa sauvegarde en ligne.
/// Les signalements et messages envoyés (l'auteur relit ses messages mais ne
/// peut pas les effacer) sont effacés sur demande (voir la politique de
/// confidentialité).
class AccountCloudData {
  AccountCloudData(this.uid, [FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _db;

  Future<void> erase() async {
    final backend = FirestoreGroupBackend(_db);
    final groups = await _db
        .collection('groups')
        .where('memberUids', arrayContains: uid)
        .get();
    for (final d in groups.docs) {
      final g = Group.fromMap(d.id, d.data());
      final others = g.memberUids.where((u) => u != uid);
      if (others.isNotEmpty) {
        for (final sub in ['parts', 'quizScores']) {
          final mine = await d.reference
              .collection(sub)
              .where('uid', isEqualTo: uid)
              .get();
          await _deleteAll(mine.docs);
        }
      }
      await backend.leave(g);
    }
    try {
      final drafts = await _db
          .collection('quizQuestions')
          .where('authorUid', isEqualTo: uid)
          .where('status', isEqualTo: 'draft')
          .get();
      await _deleteAll(drafts.docs);
    } on FirebaseException catch (e) {
      // Pas relecteur : la banque ne lui est pas lisible, rien à effacer.
      if (e.code != 'permission-denied') rethrow;
    }
    for (final col in ['testers', 'reviewers']) {
      try {
        await _db.collection(col).doc(uid).delete();
      } on FirebaseException catch (e) {
        // Anciennes règles (avant la suppression de compte) : rien de bloquant.
        if (e.code != 'permission-denied' && e.code != 'not-found') rethrow;
      }
    }
    try {
      await FirestoreBackupRemote(_db).erase(uid);
    } on FirebaseException catch (e) {
      // Règles pas encore publiées : rien de bloquant.
      if (e.code != 'permission-denied' && e.code != 'not-found') rethrow;
    }
  }

  Future<void> _deleteAll(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    for (var i = 0; i < docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }
}
