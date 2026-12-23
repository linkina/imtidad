import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/events/event_dialog.dart';
import 'package:imtidad/src/quran/sura_names.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imtidad/src/app/official_hijri.dart';
import 'package:imtidad/src/events/eid_flyer.dart';
import 'package:imtidad/src/events/eid_watch.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminders_test.dart' show casablanca;

void main() {
  late PrayerSettings prayers;
  final casa = tz.getLocation;

  setUpAll(tzdata.initializeTimeZones);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prayers = await PrayerSettings.open();
    await prayers.setCity(casablanca);
  });

  tz.TZDateTime at(int month, int day, int hour, [int minute = 0]) =>
      tz.TZDateTime(casa('Africa/Casablanca'), 2027, month, day, hour, minute);

  // 1 Chawwal noté au 10 mars 2027, 1 Dhou al-Hijja au 8 mai (l'Aïd le 17).
  final fitr = OfficialMonth(1448, 10, DateTime.utc(2027, 3, 10));
  final adha = OfficialMonth(1448, 12, DateTime.utc(2027, 5, 8));

  test('rien tant que la date du pays n\'est pas notée', () {
    expect(eidNotice(const [], prayers, 0, at(3, 9, 20)), isNull);
    final ramadan = OfficialMonth(1448, 9, DateTime.utc(2027, 2, 8));
    expect(eidNotice([ramadan], prayers, 0, at(3, 9, 20)), isNull);
  });

  test('Aïd al-Fitr noté le soir même : envoi tout de suite', () {
    final now = at(3, 9, 20, 15);
    final n = eidNotice([fitr], prayers, 0, now)!;
    expect(n.eid, Eid.fitr);
    expect(n.day, DateTime(2027, 3, 10));
    expect(n.key, 'eidFitr-1448');
    expect(n.from.day, 9);
    expect(n.from.isBefore(now), isTrue);
    expect(eidNoticeTime(n, now), now);
  });

  test('Aïd al-Adha connu dix jours avant : au Maghrib de la veille', () {
    final now = at(5, 9, 12);
    final n = eidNotice([fitr, adha], prayers, 0, now)!;
    expect(n.eid, Eid.adha);
    expect(n.day, DateTime(2027, 5, 17));
    final t = eidNoticeTime(n, now);
    expect(t, n.from);
    expect((t.month, t.day), (5, 16));
    expect(t.hour, inInclusiveRange(18, 21));
  });

  test('jamais en pleine nuit, et plus rien le soir de la fête', () {
    final night = at(3, 10, 2);
    final n = eidNotice([fitr], prayers, 0, night)!;
    expect(eidNoticeTime(n, night), at(3, 10, 7));
    expect(eidNotice([fitr], prayers, 0, at(3, 10, 18)), isNull);
  });

  test('l\'ajustement de l\'utilisateur décale la fête', () {
    final n = eidNotice([fitr], prayers, 1, at(3, 1, 12))!;
    expect(n.day, DateTime(2027, 3, 9));
  });

  test('recherche en ligne : seulement autour de la prochaine fête', () {
    final now = DateTime(2027, 1, 15);
    final day = nextEidDay(Eid.fitr, now, 0);
    expect(hijriOf(day, 0).hMonth, 10);
    final p = eidWatchPeriod(now, 0);
    expect(p.start, DateTime(day.year, day.month, day.day - 3, eidWatchHour));
    expect(p.end.isAfter(day), isTrue);
    // Quatre jours après, on prépare l'Aïd al-Adha.
    final after = DateTime(day.year, day.month, day.day + 4);
    expect(
      eidWatchPeriod(after, 0).start.isAfter(day.add(const Duration(days: 50))),
      isTrue,
    );
  });

  test('la notification ouvre les vœux', () {
    final uri = notificationUri(EidWatch.payload(Eid.adha))!;
    expect(uri.host, 'eid');
    expect(uri.queryParameters['e'], 'adha');
  });

  testWidgets('la fenêtre s\'ouvre le jour de l\'Aïd, une seule fois', (
    tester,
  ) async {
    await tester.runAsync(SuraNames.load);
    appSettings = await AppSettings.open();
    prayerSettings = prayers;
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    final day = nextEidDay(Eid.fitr, DateTime(2027, 1, 15), 0);
    final now = DateTime(day.year, day.month, day.day, 9);
    final shown = maybeShowEvent(context, now: now);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EidDialog), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(await shown, isTrue);
    expect(find.byType(EidDialog), findsNothing);
    expect(await maybeShowEvent(context, now: now), isFalse);
  });
}
