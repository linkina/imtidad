import 'package:firebase_auth/firebase_auth.dart';
import 'package:sembast/sembast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../account/account_service.dart';
import '../firebase/firebase_boot.dart';
import 'cloud_backup.dart';

/// Prépare la sauvegarde en ligne et lance la sauvegarde automatique si le
/// compte est relié à Google.
Future<void> startCloudBackup(Database db) async {
  final backup = await ensureCloudBackup(db);
  if (backup == null) return;
  await account.start();
  final uid = googleUid();
  if (uid != null) await backup.autoBackup(uid);
}

/// Démarre le service (null sans réseau au premier lancement).
Future<CloudBackup?> ensureCloudBackup(Database db) async {
  if (cloudBackup != null) return cloudBackup;
  if (!await FirebaseBoot.ensure()) return null;
  final prefs = await SharedPreferences.getInstance();
  return cloudBackup ??= CloudBackup(db, FirestoreBackupRemote(), prefs);
}

/// Identifiant du compte s'il est relié à Google, sinon null.
String? googleUid() =>
    account.isGoogle ? FirebaseAuth.instance.currentUser?.uid : null;
