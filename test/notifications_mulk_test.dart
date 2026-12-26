import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/prayer/city.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/notifications_screen.dart';
import 'package:imtidad/src/review/review_progress.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  // Sans le plugin Android des notifications, absent des tests.
  testWidgets("Al-Mulk : heure fixe, puis retour à l'Isha", (t) async {
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        'remind.mulk': true,
        'remind.mulkMinutes': 22 * 60,
      });
      appSettings = await AppSettings.open();
      prayerSettings = await PrayerSettings.open();
      reviewProgress = await ReviewProgress.open();
      await prayerSettings.setCity(
        const City(
          name: 'Casablanca',
          country: 'MA',
          latitude: 33.5883,
          longitude: -7.6114,
          timezone: 'Africa/Casablanca',
        ),
      );
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('notif.db'),
      );
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NotificationsScreen(),
      ),
    );
    await t.pump();

    final follow = find.text("Suivre l'Isha (30 min après)");
    await t.scrollUntilVisible(
      follow,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(follow);
    await t.pump();
    expect(find.text("30 min après l'Isha"), findsNothing);
    await t.tap(follow);
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
    expect(appSettings.mulkMinutes, isNull);
    expect(follow, findsNothing);
    expect(find.text("30 min après l'Isha"), findsOneWidget);
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
