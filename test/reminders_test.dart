import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/prayer/city.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/prayer/prayer_times.dart';
import 'package:imtidad/src/reminders/reminders.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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
    // Al-Kahf à 10 h, adhkar du soir après l'Asr, Al-Mulk après l'Isha.
    expect(today, ['kahf', 'adhkar-soir', 'mulk', 'hifz', 'série']);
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
    expect(shown, ['kahf', 'mulk', 'série']);
  });

  test(
    "Al-Mulk : 30 min après l'Isha, 21 h sans ville, heure choisie",
    () async {
      SharedPreferences.setMockInitialValues({});
      final app = await AppSettings.open();
      final prayers = await PrayerSettings.open();
      final location = tz.getLocation('Africa/Casablanca');
      final now = tz.TZDateTime(location, 2026, 12, 11, 9);

      List<tz.TZDateTime> times() =>
          mulkReminderTimes(app, prayers, location, now);

      expect((times().first.hour, times().first.minute), (21, 0));

      await prayers.setCity(casablanca);
      expect(times(), hasLength(15));
      for (final t in times()) {
        final isha = computeWithSettings(
          casablanca,
          DateTime(t.year, t.month, t.day),
          prayers,
        )[PrayerName.isha];
        expect(t.difference(isha), const Duration(minutes: 30));
      }

      // Une heure déjà choisie est gardée.
      await app.setReminderPrefs(mulkMinutes: 22 * 60 + 15);
      expect((times().first.hour, times().first.minute), (22, 15));
      await app.followIshaForMulk();
      expect(times().first.hour, isNot(22));

      // Rappel de la veille encore à venir après minuit.
      const north = City(
        name: 'Glasgow',
        country: 'GB',
        latitude: 55.86,
        longitude: -4.25,
        timezone: 'Europe/London',
      );
      await prayers.setCity(north);
      final london = tz.getLocation('Europe/London');
      final eve = mulkReminderTime(app, prayers, london, DateTime(2026, 6, 20));
      final before = eve.subtract(const Duration(minutes: 1));
      expect(mulkReminderTimes(app, prayers, london, before).first, eve);
    },
  );

  test('carte Al-Mulk : ouverte avec le rappel, au plus tard à 23 h', () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppSettings.open();
    final prayers = await PrayerSettings.open();
    final day = DateTime(2026, 12, 26);
    expect(mulkOpening(prayers, day), 20 * 60);

    await prayers.setCity(casablanca);
    final from = mulkOpening(prayers, day);
    final reminder = mulkReminderTime(
      app,
      prayers,
      tz.getLocation('Africa/Casablanca'),
      day,
    );
    expect(from, reminder.hour * 60 + reminder.minute);
    bool shown(DateTime t) => currentChallenges(
      t,
      mulkFrom: mulkOpening(prayers, t),
    ).contains(ChallengeId.mulk);
    final open = day.add(Duration(minutes: from));
    expect(shown(open.subtract(const Duration(minutes: 1))), isFalse);
    expect(shown(open), isTrue);
    expect(shown(DateTime(2026, 12, 27, 1, 59)), isTrue);
    expect(shown(DateTime(2026, 12, 27, 2)), isFalse);

    await prayers.setCity(
      const City(
        name: 'Glasgow',
        country: 'GB',
        latitude: 55.86,
        longitude: -4.25,
        timezone: 'Europe/London',
      ),
    );
    expect(mulkOpening(prayers, DateTime(2026, 6, 20)), 23 * 60);
  });
}
