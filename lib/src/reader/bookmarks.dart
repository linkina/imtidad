import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../quran/quran_repository.dart';

class Bookmark {
  const Bookmark({
    required this.riwaya,
    required this.sura,
    required this.verse,
    required this.createdAt,
  });

  final Riwaya riwaya;
  final int sura;
  final int verse;
  final DateTime createdAt;

  String get key => '${riwaya.name}:$sura:$verse';
}

/// Marque-pages (ou versets aimés), gardés dans la base locale.
class BookmarkStore extends ChangeNotifier {
  BookmarkStore._(this._db, this._items, this._store);

  final Database _db;
  final List<Bookmark> _items;
  final StoreRef<String, Map<String, Object?>> _store;

  /// [name] : « bookmarks » pour les marque-pages, « liked » pour les
  /// versets aimés.
  static Future<BookmarkStore> open(
    Database db, {
    String name = 'bookmarks',
  }) async {
    final store = stringMapStoreFactory.store(name);
    final records = await store.find(db);
    final items = <Bookmark>[];
    for (final r in records) {
      final riwaya = Riwaya.values.where((x) => x.name == r.value['riwaya']);
      if (riwaya.isEmpty) continue;
      items.add(
        Bookmark(
          riwaya: riwaya.first,
          sura: r.value['sura']! as int,
          verse: r.value['verse']! as int,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            r.value['createdAt']! as int,
          ),
        ),
      );
    }
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return BookmarkStore._(db, items, store);
  }

  /// Marque-pages de [riwaya], du plus récent au plus ancien.
  List<Bookmark> forRiwaya(Riwaya riwaya) =>
      _items.where((b) => b.riwaya == riwaya).toList();

  bool contains(Riwaya riwaya, int sura, int verse) => _items.any(
    (b) => b.riwaya == riwaya && b.sura == sura && b.verse == verse,
  );

  Future<void> toggle(Riwaya riwaya, int sura, int verse) async {
    final existing = _items.where(
      (b) => b.riwaya == riwaya && b.sura == sura && b.verse == verse,
    );
    if (existing.isNotEmpty) {
      final b = existing.first;
      _items.remove(b);
      await _store.record(b.key).delete(_db);
    } else {
      final b = Bookmark(
        riwaya: riwaya,
        sura: sura,
        verse: verse,
        createdAt: DateTime.now(),
      );
      _items.insert(0, b);
      await _store.record(b.key).put(_db, {
        'riwaya': riwaya.name,
        'sura': sura,
        'verse': verse,
        'createdAt': b.createdAt.millisecondsSinceEpoch,
      });
    }
    notifyListeners();
  }
}

late BookmarkStore bookmarkStore;

/// Versets aimés (cœur).
late BookmarkStore likedStore;
