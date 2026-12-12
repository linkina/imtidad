import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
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
  WidgetsBinding.instance.addObserver(_BackupOnLeave(backup));
  final uid = googleUid();
  if (uid != null) await backup.autoBackup(uid);
}

/// Sauvegarde quand l'app passe en arrière-plan, si l'avancement a changé.
class _BackupOnLeave with WidgetsBindingObserver {
  _BackupOnLeave(this.backup);

  final CloudBackup backup;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden) {
      return;
    }
    final uid = googleUid();
    if (uid == null) return;
    backup.backupIfChanged(uid).catchError((_) => false);
  }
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
