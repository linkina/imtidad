import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'src/audio/recitation_player.dart';
import 'src/app/hijri_date.dart';
import 'src/app/imtidad_app.dart';
import 'src/app/official_hijri.dart';
import 'src/app/device.dart';
import 'src/app/settings.dart';
import 'src/app/usage_stats.dart';
import 'src/challenges/challenge_control.dart';
import 'src/firebase/review_sync.dart';
import 'src/prayer/prayer_settings.dart';
import 'src/backup/backup_service.dart';
import 'src/storage/local_db.dart';
import 'src/storage/local_stores.dart';
import 'src/wird/wird_store.dart';
import 'src/review/review_progress.dart';
import 'src/siyam/siyam_store.dart';
import 'src/quran/sura_names.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  useArabicDigitsInDates();
  tzdata.initializeTimeZones();
  appSettings = await AppSettings.open();
  // L'écran ne s'éteint pas pendant la lecture ou l'écoute (réglable).
  unawaited(Device.keepScreenOn(appSettings.keepScreenOn));
  await SuraNames.load();
  prayerSettings = await PrayerSettings.open();
  unawaited(prayerSettings.fillArabicCityName().catchError((_) {}));
  // Dates hégiriennes officielles du pays (gardées sur le téléphone).
  officialHijri
    ..countryOf = (() => hijriCountry(prayerSettings.city?.country))
    ..loadCache(await SharedPreferences.getInstance());
  // Réglages des défis tenus dans la console Firebase (gardés aussi).
  challengeControl.loadCache(await SharedPreferences.getInstance());
  reviewProgress = await ReviewProgress.open();
  await openLocalStores(await openLocalDb());
  officialHijri.addListener(() {
    siyamStore.calendarChanged();
    appSettings.calendarChanged();
  });
  unawaited(refreshOfficialHijri().catchError((_) {}));
  unawaited(refreshChallengeControl().catchError((_) {}));
  // Sans attendre : le texte du Coran se charge en arrière-plan.
  unawaited(refreshKhatmaPlan().catchError((_) {}));
  // Pas plus de quelques secondes d'attente si le réseau manque.
  await ReviewSync.start(reviewProgress)
      .timeout(const Duration(seconds: 8), onTimeout: () {});
  await RecitationPlayer.init();
  // Sans attendre : sauvegarde en ligne automatique (compte Google).
  unawaited(startCloudBackup(localDatabase).catchError((_) {}));
  // Statistiques d'utilisation : coupées tant que la personne n'a pas dit oui.
  await usageStats.load();
  runApp(
    ValueListenableBuilder<int>(
      valueListenable: appGeneration,
      builder: (context, gen, _) => ImtidadApp(key: ValueKey('app-$gen')),
    ),
  );
}
