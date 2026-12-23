import 'dart:convert';

import 'package:sembast/sembast.dart';

/// Stores de la base locale copiés dans la sauvegarde en ligne. Les cercles
/// (`groups_state`) n'y sont pas : ils sont déjà en ligne.
const backupStores = [
  'bookmarks',
  'liked',
  'wird_state',
  'wird_days',
  'siyam_state',
  'siyam_days',
  'hifz_state',
  'hifz_cards',
  'hifz_days',
  'hifz_errors',
  'hifz_recitations',
  'adhkar_state',
  'adhkar_days',
  'ramadan_state',
  'qadr_nights',
  'challenges_state',
];

/// Version du format de sauvegarde.
const backupFormat = 1;

/// Taille maximale d'un morceau (en caractères), pour rester sous la limite
/// d'un document Firestore (1 Mio) même avec des caractères arabes.
const backupChunkSize = 300000;

/// Copie des stores locaux : nom du store → (clé → valeur).
Future<Map<String, Map<String, Object?>>> exportLocal(Database db) async {
  final out = <String, Map<String, Object?>>{};
  for (final name in backupStores) {
    final records = await stringMapStoreFactory.store(name).find(db);
    out[name] = {for (final r in records) r.key: r.value};
  }
  return out;
}

/// Remplace les stores locaux par ceux de la sauvegarde, en une transaction.
/// Un store absent de [data] est vidé (la sauvegarde fait foi).
Future<void> importLocal(
  Database db,
  Map<String, Map<String, Object?>> data,
) async {
  await db.transaction((txn) async {
    for (final name in backupStores) {
      final store = stringMapStoreFactory.store(name);
      await store.delete(txn);
      final records = data[name] ?? const {};
      for (final e in records.entries) {
        final v = e.value;
        if (v is Map) {
          await store.record(e.key).put(txn, Map<String, Object?>.from(v));
        }
      }
    }
  });
}

/// Nombre total d'enregistrements (pour savoir si une copie est vide).
int recordCount(Map<String, Map<String, Object?>> data) =>
    data.values.fold(0, (n, m) => n + m.length);

/// Découpe la copie en morceaux de texte JSON.
List<String> encodeBackup(Map<String, Map<String, Object?>> data) {
  final json = jsonEncode({'format': backupFormat, 'stores': _finite(data)});
  return [
    for (var i = 0; i < json.length; i += backupChunkSize)
      json.substring(i, (i + backupChunkSize).clamp(0, json.length)),
  ];
}

/// JSON n'accepte pas NaN ni l'infini : ils deviennent 0.
Object? _finite(Object? v) {
  if (v is double) return v.isFinite ? v : 0;
  if (v is Map) {
    return {for (final e in v.entries) '${e.key}': _finite(e.value)};
  }
  if (v is List) return [for (final x in v) _finite(x)];
  return v;
}

/// Inverse de [encodeBackup]. Lève une [FormatException] si le texte est
/// abîmé ou d'un format plus récent que l'app.
Map<String, Map<String, Object?>> decodeBackup(List<String> chunks) {
  final root = jsonDecode(chunks.join());
  if (root is! Map || root['stores'] is! Map) {
    throw const FormatException('Sauvegarde illisible');
  }
  final format = root['format'];
  if (format is! int || format > backupFormat) {
    throw const FormatException('Sauvegarde trop récente pour cette version');
  }
  final stores = root['stores'] as Map;
  return {
    for (final e in stores.entries)
      if (e.key is String && e.value is Map)
        e.key as String: Map<String, Object?>.from(e.value as Map),
  };
}

/// Empreinte stable d'une sauvegarde (FNV-1a 32 bits), pour savoir si
/// l'avancement a changé depuis le dernier envoi.
String backupHash(List<String> chunks) {
  var h = 0x811c9dc5;
  for (final c in chunks) {
    for (final u in c.codeUnits) {
      h ^= u;
      h = (h * 0x01000193) & 0xffffffff;
    }
  }
  return h.toRadixString(16);
}
