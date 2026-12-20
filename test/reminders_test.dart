import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/prayer/city.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/reminders.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const casablanca = City(
  name: 'Casablanca',
  country: 'MA',
  latitude: 33.5883,
  longitude: -7.6114,
  timezone: 'Africa/Casablanca',
);

final texts = ReminderTexts(
  fastTitle: (_) => 'jeûne',
  fastBody: (_) => '',
  hifzTitle: 'hifz',
  hifzBody: '',
  wirdTitle: 'wird',
  wirdBody: '',
  streakTitle: 'série',
  streakBody: '',
  kahfTitle: 'kahf',
  kahfBody: '',
  mulkTitle: 'mulk',
  mulkBody: '',
  adhkarMorningTitle: 'adhkar-matin',
  adhkarEveningTitle: 'adhkar-soir',
  adhkarBody: '',
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('rappels des 14 jours et mode calme', () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppSettings.open();
    final prayers = await PrayerSettings.open();
    await prayers.setCity(casablanca);
    final db = await newDatabaseFactoryMemory().openDatabase('r.db');
    final now = DateTime(2026, 12, 11, 9); // vendredi matin
    final wird = await WirdStore.open(db, clock: () => now);
    final hifz = await HifzStore.open(db, clock: () => now);
    final siyam = await SiyamStore.open(db, clock: () => now);
    final adhkar = await AdhkarStore.open(db, clock: () => now);
    await wird.setReminders(remind: true, remindStreak: true);
    await hifz.setReminder(on: true);
    await app.setReminderPrefs(kahf: true, mulk: true);
    await adhkar.setReminders(morning: true, evening: true);

    List<PlannedReminder> plan() => planReminders(
      app: app,
      prayers: prayers,
      wird: wird,
      hifz: hifz,
      siyam: siyam,
      adhkar: adhkar,
      texts: texts,
      now: now,
    );

    final all = plan();
    final today = all.where((r) => r.time.day == 11).map((r) => r.title);
    // 8 h et le Fajr sont passés : ni wird ni adhkar du matin ce matin ;
    // Al-Kahf à 10 h, adhkar du soir après l'Asr.
    expect(today, ['kahf', 'adhkar-soir', 'hifz', 'série', 'mulk']);
    final evening = all.firstWhere((r) => r.title == 'adhkar-soir');
    expect(evening.time.hour, 15);
    expect(all.where((r) => r.title == 'adhkar-matin'), hasLength(14));
    expect(all.where((r) => r.title == 'kahf'), hasLength(3));

    await app.setReminderPrefs(calm: true, calmMax: 2);
    final calm = plan().where((r) => r.time.day == 11).map((r) => r.title);
    // Les plus importants d'abord : les adhkar, puis le hifz.
    expect(calm, ['adhkar-soir', 'hifz']);

    // Sections sans onglet (Adhkar, Hifz) : plus aucun de leurs rappels.
    await app.setReminderPrefs(calm: false);
    await app.setSections([AppSection.wird, AppSection.siyam]);
    final shown = plan().where((r) => r.time.day == 11).map((r) => r.title);
    expect(shown, ['kahf', 'série', 'mulk']);
  });
}
