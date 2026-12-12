import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart' show Database;
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_data.dart';

/// Sauvegarde enregistrée en ligne (sans son contenu).
class BackupInfo {
  const BackupInfo({
    required this.savedAt,
    required this.records,
    required this.parts,
  });

  final DateTime savedAt;

  /// Nombre d'enregistrements (marque-pages, jours de wird…).
  final int records;

  /// Identifiants des morceaux, dans l'ordre.
  final List<String> parts;
}

/// Lieu où la sauvegarde est rangée (Firestore, ou mémoire dans les tests).
abstract class BackupRemote {
  Future<BackupInfo?> info(String uid);
  Future<List<String>> readParts(String uid, List<String> parts);

  /// Écrit les morceaux puis la fiche, et efface les anciens morceaux.
  Future<void> write(String uid, List<String> chunks, int records, DateTime at);
  Future<void> erase(String uid);
}

/// `backups/{uid}` (fiche) et `backups/{uid}/parts/{id}` (morceaux de JSON).
/// Les règles Firestore limitent chaque document à son propriétaire.
class FirestoreBackupRemote implements BackupRemote {
  FirestoreBackupRemote([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('backups').doc(uid);

  @override
  Future<BackupInfo?> info(String uid) async {
    final snap = await _doc(uid).get();
    final d = snap.data();
    if (d == null) return null;
    final at = d['savedAt'];
    return BackupInfo(
      savedAt: at is Timestamp ? at.toDate() : DateTime.now(),
      records: (d['records'] as num?)?.toInt() ?? 0,
      parts: [for (final p in (d['parts'] as List? ?? const [])) '$p'],
    );
  }

  @override
  Future<List<String>> readParts(String uid, List<String> parts) async {
    final out = <String>[];
    for (final id in parts) {
      final snap = await _doc(uid).collection('parts').doc(id).get();
      final data = snap.data()?['data'];
      if (data is! String) throw const FormatException('Morceau manquant');
      out.add(data);
    }
    return out;
  }

  @override
  Future<void> write(
    String uid,
    List<String> chunks,
    int records,
    DateTime at,
  ) async {
    final old = await info(uid);
    final gen = at.microsecondsSinceEpoch.toRadixString(36);
    final ids = [for (var i = 0; i < chunks.length; i++) '${gen}_$i'];
    // Les morceaux d'abord : la fiche ne pointe vers eux qu'une fois écrits.
    for (var i = 0; i < chunks.length; i++) {
      await _doc(uid)
          .collection('parts')
          .doc(ids[i])
          .set({'data': chunks[i], 'index': i});
    }
    await _doc(uid).set({
      'format': backupFormat,
      'savedAt': FieldValue.serverTimestamp(),
      'records': records,
      'parts': ids,
    });
    for (final id in old?.parts ?? const <String>[]) {
      if (!ids.contains(id)) {
        await _doc(uid).collection('parts').doc(id).delete();
      }
    }
  }

  @override
  Future<void> erase(String uid) async {
    final parts = await _doc(uid).collection('parts').get();
    for (final p in parts.docs) {
      await p.reference.delete();
    }
    await _doc(uid).delete();
  }
}

enum BackupOutcome { done, failed }

enum RestoreOutcome { done, empty, failed }

/// Sauvegarde en ligne de l'avancement (compte Google seulement).
///
/// Garde-fou : la sauvegarde automatique n'écrit en ligne que si ce
/// téléphone a déjà sauvegardé ou restauré pour ce compte, ou si aucune
/// sauvegarde n'existe encore. Un téléphone neuf ne remplace donc jamais
/// une sauvegarde existante sans que la personne le demande.
class CloudBackup extends ChangeNotifier {
  CloudBackup(this._db, this._remote, this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Database _db;
  final BackupRemote _remote;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const _ownerKey = 'backup_owner_uid';
  static const _lastKey = 'backup_last_ms';
  static const _hashKey = 'backup_hash';

  /// Écart minimal entre deux sauvegardes faites en quittant l'app.
  static const changedEvery = Duration(minutes: 10);

  /// Intervalle de la sauvegarde automatique.
  static const autoEvery = Duration(hours: 20);

  bool _busy = false;
  bool get busy => _busy;

  BackupInfo? _info;
  bool _infoLoaded = false;

  /// Sauvegarde en ligne connue (après [refresh]).
  BackupInfo? get info => _info;
  bool get infoLoaded => _infoLoaded;

  /// Ce téléphone sauvegarde-t-il pour [uid] ?
  bool isOwner(String uid) => _prefs.getString(_ownerKey) == uid;

  DateTime? get lastLocalBackup {
    final ms = _prefs.getInt(_lastKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> refresh(String uid) async {
    try {
      _info = await _remote.info(uid);
      _infoLoaded = true;
    } catch (e) {
      debugPrint('Sauvegarde : lecture impossible : $e');
    }
    notifyListeners();
  }

  Future<T> _run<T>(Future<T> Function() f) async {
    _busy = true;
    notifyListeners();
    try {
      return await f();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Envoie l'avancement de ce téléphone (remplace la sauvegarde en ligne).
  Future<BackupOutcome> backupNow(String uid) => _run(() async {
    try {
      final data = await exportLocal(_db);
      await _send(uid, data, encodeBackup(data));
      return BackupOutcome.done;
    } catch (e) {
      debugPrint('Sauvegarde : envoi impossible : $e');
      return BackupOutcome.failed;
    }
  });

  Future<void> _send(
    String uid,
    Map<String, Map<String, Object?>> data,
    List<String> chunks,
  ) async {
    final now = _clock();
    final records = recordCount(data);
    await _remote.write(uid, chunks, records, now);
    await _prefs.setString(_ownerKey, uid);
    await _prefs.setInt(_lastKey, now.millisecondsSinceEpoch);
    await _prefs.setString(_hashKey, backupHash(chunks));
    _info = BackupInfo(savedAt: now, records: records, parts: const []);
    _infoLoaded = true;
  }

  /// En quittant l'app : envoie l'avancement s'il a changé depuis la
  /// dernière sauvegarde (au plus toutes les [changedEvery]), et seulement
  /// si ce téléphone sauvegarde déjà pour ce compte. Renvoie true si une
  /// sauvegarde a été envoyée.
  Future<bool> backupIfChanged(String uid) async {
    if (_busy || !isOwner(uid)) return false;
    final last = lastLocalBackup;
    if (last != null && _clock().difference(last) < changedEvery) {
      return false;
    }
    final data = await exportLocal(_db);
    final chunks = encodeBackup(data);
    if (backupHash(chunks) == _prefs.getString(_hashKey)) return false;
    final outcome = await _run(() async {
      try {
        await _send(uid, data, chunks);
        return BackupOutcome.done;
      } catch (e) {
        debugPrint('Sauvegarde : envoi impossible : $e');
        return BackupOutcome.failed;
      }
    });
    return outcome == BackupOutcome.done;
  }

  /// Remplace l'avancement de ce téléphone par la sauvegarde en ligne.
  Future<RestoreOutcome> restore(String uid) => _run(() async {
    try {
      final info = await _remote.info(uid);
      if (info == null || info.parts.isEmpty) return RestoreOutcome.empty;
      final data = decodeBackup(await _remote.readParts(uid, info.parts));
      await importLocal(_db, data);
      await _prefs.setString(
        _hashKey,
        backupHash(encodeBackup(await exportLocal(_db))),
      );
      await _prefs.setString(_ownerKey, uid);
      await _prefs.setInt(_lastKey, _clock().millisecondsSinceEpoch);
      _info = info;
      _infoLoaded = true;
      return RestoreOutcome.done;
    } catch (e) {
      debugPrint('Sauvegarde : restauration impossible : $e');
      return RestoreOutcome.failed;
    }
  });

  /// Sauvegarde automatique, au plus une fois par [autoEvery]. Renvoie true
  /// si une sauvegarde a été envoyée.
  Future<bool> autoBackup(String uid) async {
    if (_busy) return false;
    final last = lastLocalBackup;
    if (isOwner(uid) && last != null && _clock().difference(last) < autoEvery) {
      return false;
    }
    if (!isOwner(uid)) {
      // Téléphone pas encore lié à ce compte : seulement s'il n'y a rien en
      // ligne, et si ce téléphone a quelque chose à sauvegarder.
      try {
        if (await _remote.info(uid) != null) return false;
      } catch (_) {
        return false;
      }
      if (recordCount(await exportLocal(_db)) == 0) return false;
    }
    return await backupNow(uid) == BackupOutcome.done;
  }

  /// Oublie le lien avec le compte (déconnexion, suppression).
  Future<void> forget() async {
    await _prefs.remove(_ownerKey);
    await _prefs.remove(_lastKey);
    await _prefs.remove(_hashKey);
    _info = null;
    _infoLoaded = false;
    notifyListeners();
  }
}

/// null tant que Firebase n'a pas démarré.
CloudBackup? cloudBackup;
