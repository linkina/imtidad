import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/hifz/hifz_tab.dart';
import 'package:imtidad/src/more/settings_screen.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/prayer/prayer_settings_screen.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reminders/notifications_screen.dart';
import 'package:imtidad/src/review/review_progress.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:imtidad/src/wird/wird_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// Les rappels se règlent seulement dans l'écran Notifications, jamais dans
/// les pages des sections.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  late AppLocalizations l10n;

  Future<void> show(WidgetTester t, Widget page) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(800, 5000);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      prayerSettings = await PrayerSettings.open();
      reviewProgress = await ReviewProgress.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('rappels.db'),
      );
      final text = await quranRepository.load(appSettings.riwaya);
      await hifzStore.completeSetup(appSettings.riwaya, text, const []);
      l10n = await AppLocalizations.delegate.load(const Locale('fr'));
    });
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: page),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('la page Hifz garde le rythme, sans rappel', (t) async {
    await show(t, const HifzTab());
    expect(find.text(l10n.hifzSettings), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.text(l10n.hifzReminder), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('la page Wird est sans rappel', (t) async {
    await show(t, const WirdTab());
    expect(find.text(l10n.challengesWird), findsOneWidget);
    expect(find.text(l10n.wirdReminder), findsNothing);
    expect(find.text(l10n.streakReminder), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('les heures de prière sont sans notification', (t) async {
    await show(t, const PrayerSettingsScreen());
    expect(find.text(l10n.prayerAdjustments), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('Réglages ouvre Notifications, avec tous les rappels', (t) async {
    await show(t, const SettingsScreen());
    await t.tap(find.text(l10n.notificationsTitle));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(NotificationsScreen), findsOneWidget);
    for (final label in [
      l10n.wirdReminder,
      l10n.streakReminder,
      l10n.hifzReminder,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await t.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, l10n.hifzReminder),
        matching: find.byType(Switch),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(seconds: 1));
    expect(hifzStore.reminder, isTrue);
    // Sans le plugin Android des notifications, absent des tests.
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
