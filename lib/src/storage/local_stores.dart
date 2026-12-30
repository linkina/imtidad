import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart';

import '../adhkar/adhkar_store.dart';
import '../app/settings.dart';
import '../challenges/laylat_qadr.dart';
import '../challenges/dhikr_challenges.dart';
import '../groups/groups_store.dart';
import '../hifz/hifz_store.dart';
import '../ramadan/ramadan_wird.dart';
import '../reader/bookmarks.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';

/// Base locale ouverte au démarrage.
late Database localDatabase;

/// Change après une restauration : l'app est reconstruite avec les stores
/// rouverts (voir main.dart).
final appGeneration = ValueNotifier<int>(0);

/// Ouvre (ou rouvre) les stores de la base locale.
Future<void> openLocalStores(Database db) async {
  localDatabase = db;
  bookmarkStore = await BookmarkStore.open(db);
  likedStore = await BookmarkStore.open(db, name: 'liked');
  wirdStore = await WirdStore.open(db);
  siyamStore = await SiyamStore.open(db);
  hifzStore = await HifzStore.open(db);
  adhkarStore = await AdhkarStore.open(db);
  groupsStore = await GroupsStore.open(db);
  ramadanWird = await RamadanWird.open(db);
  qadrStore = await QadrStore.open(db);
  // Restes de l'ancien mode test (aussi dans une sauvegarde restaurée).
  bool toCome(int hYear) =>
      ramadanToCome(hYear, DateTime.now(), appSettings.hijriAdjust);
  await ramadanWird.clearIfToCome(toCome);
  await qadrStore.clearYearsToCome(toCome);
  dhikrChallengeStore = await DhikrChallengeStore.open(db);
}

/// Après une restauration : rouvre les stores et reconstruit l'app.
Future<void> reloadLocalStores() async {
  await openLocalStores(localDatabase);
  appGeneration.value++;
}
