import 'package:cloud_firestore/cloud_firestore.dart';

import '../backup/cloud_backup.dart';
import '../groups/firestore_group_backend.dart';
import '../groups/group_models.dart';

/// Nom laissé sur les parts déjà lues d'une personne qui a supprimé son
/// compte (la khatma du cercle reste juste, mais le nom disparaît).
const deletedMemberName = '—';

/// Efface les données en ligne d'un compte (Firestore), avant la suppression
/// du compte Firebase lui-même :
/// - quitte chaque cercle (la créatrice le confie au membre suivant, ou le
///   supprime si elle est seule), après avoir retiré son nom de ses parts ;
/// - supprime sa fiche testeur et sa sauvegarde en ligne.
/// Les signalements et messages envoyés ne sont pas lisibles par leur auteur :
/// ils sont effacés sur demande (voir la politique de confidentialité).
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
        // Seules ses parts gardent une trace : on enlève le nom.
        final mine = await d.reference
            .collection('parts')
            .where('uid', isEqualTo: uid)
            .get();
        if (mine.docs.isNotEmpty) {
          final batch = _db.batch();
          for (final p in mine.docs) {
            batch.update(p.reference, {'name': deletedMemberName});
          }
          await batch.commit();
        }
      }
      await backend.leave(g);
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
}
