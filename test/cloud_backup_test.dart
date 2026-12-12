import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/backup/backup_data.dart';
import 'package:imtidad/src/backup/cloud_backup.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/bookmarks.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hifz_store_test.dart' show fakeText;

/// Sauvegarde en mémoire, à la place de Firestore.
class MemoryRemote implements BackupRemote {
  final docs = <String, (BackupInfo, List<String>)>{};
  int writes = 0;

  @override
  Future<BackupInfo?> info(String uid) async => docs[uid]?.$1;

  @override
  Future<List<String>> readParts(String uid, List<String> parts) async =>
      docs[uid]!.$2;

  @override
  Future<void> write(
    String uid,
    List<String> chunks,
    int records,
    DateTime at,
  ) async {
    writes++;
    docs[uid] = (
      BackupInfo(
        savedAt: at,
        records: records,
        parts: [for (var i = 0; i < chunks.length; i++) 'p$i'],
      ),
      chunks,
    );
  }

  @override
  Future<void> erase(String uid) async => docs.remove(uid);
}

void main() {
  final text = fakeText();
  var dbCount = 0;
  Future<Database> newDb() =>
      newDatabaseFactoryMemory().openDatabase('b${dbCount++}.db');

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('export puis import : mêmes données, groupes exclus', () async {
    final db = await newDb();
    final wird = await WirdStore.open(db);
    await wird.recordRead(Riwaya.hafs, text, [0, 1, 2]);
    final marks = await BookmarkStore.open(db);
    await marks.toggle(Riwaya.hafs, 2, 255);
    await stringMapStoreFactory.store('groups_state').record('x').put(db, {
      'a': 1,
    });

    final data = await exportLocal(db);
    expect(data.keys, isNot(contains('groups_state')));
    expect(data['bookmarks'], hasLength(1));
    final chunks = encodeBackup(data);

    final other = await newDb();
    // Données déjà présentes sur l'autre téléphone : remplacées.
    final marks2 = await BookmarkStore.open(other);
    await marks2.toggle(Riwaya.hafs, 1, 1);
    await importLocal(other, decodeBackup(chunks));

    final reopened = await BookmarkStore.open(other);
    expect(reopened.contains(Riwaya.hafs, 2, 255), isTrue);
    expect(reopened.contains(Riwaya.hafs, 1, 1), isFalse);
    final wird2 = await WirdStore.open(other);
    expect(wird2.today.verses, 3);
    expect(wird.today.verses, 3);
  });

  test('gros volume découpé en morceaux', () {
    final big = {
      'hifz_cards': {
        for (var i = 0; i < 20000; i++) 'hafs:$i': {'n': 'ب' * 20, 'i': i},
      },
    };
    final chunks = encodeBackup(big);
    expect(chunks.length, greaterThan(1));
    expect(chunks.every((c) => c.length <= backupChunkSize), isTrue);
    expect(decodeBackup(chunks)['hifz_cards'], hasLength(20000));
  });

  test('sauvegarde illisible ou trop récente refusée', () {
    expect(() => decodeBackup(['{"x":1}']), throwsFormatException);
    expect(
      () => decodeBackup(['{"format":99,"stores":{}}']),
      throwsFormatException,
    );
  });

  test('un téléphone neuf ne remplace pas une sauvegarde existante', () async {
    final remote = MemoryRemote();
    var now = DateTime(2026, 12, 12, 10);

    // Téléphone 1 : premier envoi automatique (rien en ligne).
    final db1 = await newDb();
    await (await BookmarkStore.open(db1)).toggle(Riwaya.hafs, 2, 255);
    final prefs1 = await SharedPreferences.getInstance();
    final phone1 = CloudBackup(db1, remote, prefs1, clock: () => now);
    expect(await phone1.autoBackup('u1'), isTrue);
    expect(phone1.isOwner('u1'), isTrue);
    // Pas une deuxième fois avant 20 h.
    now = now.add(const Duration(hours: 5));
    expect(await phone1.autoBackup('u1'), isFalse);
    now = now.add(const Duration(hours: 16));
    expect(await phone1.autoBackup('u1'), isTrue);
    expect(remote.writes, 2);

    // Téléphone 2, neuf, même compte : pas d'envoi automatique.
    SharedPreferences.setMockInitialValues({});
    final db2 = await newDb();
    final prefs2 = await SharedPreferences.getInstance();
    final phone2 = CloudBackup(db2, remote, prefs2, clock: () => now);
    expect(await phone2.autoBackup('u1'), isFalse);
    expect(remote.writes, 2);

    // Il restaure, puis devient le téléphone de ce compte.
    expect(await phone2.restore('u1'), RestoreOutcome.done);
    expect(phone2.isOwner('u1'), isTrue);
    final marks = await BookmarkStore.open(db2);
    expect(marks.contains(Riwaya.hafs, 2, 255), isTrue);
  });

  test('rien à sauvegarder : pas d\'envoi, restauration vide', () async {
    final remote = MemoryRemote();
    final db = await newDb();
    final prefs = await SharedPreferences.getInstance();
    final backup = CloudBackup(db, remote, prefs);
    expect(await backup.autoBackup('u2'), isFalse);
    expect(await backup.restore('u2'), RestoreOutcome.empty);
    expect(remote.writes, 0);
  });

  test(
    'en quittant l\'app : envoi seulement si l\'avancement a changé',
    () async {
      final remote = MemoryRemote();
      var now = DateTime(2026, 12, 12, 10);
      final db = await newDb();
      final marks = await BookmarkStore.open(db);
      await marks.toggle(Riwaya.hafs, 2, 255);
      final prefs = await SharedPreferences.getInstance();
      final backup = CloudBackup(db, remote, prefs, clock: () => now);

      // Téléphone pas encore lié au compte : rien.
      expect(await backup.backupIfChanged('u1'), isFalse);
      expect(await backup.backupNow('u1'), BackupOutcome.done);
      expect(remote.writes, 1);

      // Rien n'a changé : pas d'envoi, même longtemps après.
      now = now.add(const Duration(hours: 1));
      expect(await backup.backupIfChanged('u1'), isFalse);

      // Un changement, mais trop tôt après le dernier envoi : pas d'envoi.
      await marks.toggle(Riwaya.hafs, 1, 1);
      now = now.add(const Duration(minutes: 1));
      expect(await backup.backupIfChanged('u1'), isTrue);
      expect(remote.writes, 2);
      await marks.toggle(Riwaya.hafs, 1, 2);
      now = now.add(const Duration(minutes: 3));
      expect(await backup.backupIfChanged('u1'), isFalse);
      now = now.add(const Duration(minutes: 10));
      expect(await backup.backupIfChanged('u1'), isTrue);
      expect(remote.writes, 3);
    },
  );

  test('empreinte stable', () {
    expect(backupHash(['abc']), backupHash(['a', 'bc']));
    expect(backupHash(['abc']), isNot(backupHash(['abd'])));
  });
}
