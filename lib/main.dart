import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'src/adhkar/adhkar_store.dart';
import 'src/audio/recitation_player.dart';
import 'src/app/imtidad_app.dart';
import 'src/app/settings.dart';
import 'src/firebase/review_sync.dart';
import 'src/prayer/prayer_settings.dart';
import 'src/reader/bookmarks.dart';
import 'src/storage/local_db.dart';
import 'src/groups/groups_store.dart';
import 'src/hifz/hifz_store.dart';
import 'src/siyam/siyam_store.dart';
import 'src/wird/wird_store.dart';
import 'src/review/review_progress.dart';
import 'src/quran/sura_names.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  appSettings = await AppSettings.open();
  await SuraNames.load();
  prayerSettings = await PrayerSettings.open();
  reviewProgress = await ReviewProgress.open();
  final db = await openLocalDb();
  bookmarkStore = await BookmarkStore.open(db);
  likedStore = await BookmarkStore.open(db, name: 'liked');
  wirdStore = await WirdStore.open(db);
  // Sans attendre : le texte du Coran se charge en arrière-plan.
  unawaited(refreshKhatmaPlan().catchError((_) {}));
  siyamStore = await SiyamStore.open(db);
  hifzStore = await HifzStore.open(db);
  adhkarStore = await AdhkarStore.open(db);
  groupsStore = await GroupsStore.open(db);
  // Pas plus de quelques secondes d'attente si le réseau manque.
  await ReviewSync.start(reviewProgress)
      .timeout(const Duration(seconds: 8), onTimeout: () {});
  await RecitationPlayer.init();
  runApp(const ImtidadApp());
}
