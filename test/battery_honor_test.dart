import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/notifications_screen.dart';
import 'package:imtidad/src/review/review_progress.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// Ligne « batterie » en rouge : sur Honor et Huawei, « Corriger » explique
/// d'abord qu'il faut choisir « Ne pas autoriser ».
void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  for (final (brand, explains) in [('HONOR', true), ('samsung', false)]) {
    testWidgets('« Corriger » la batterie sur $brand', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      var opened = 0;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('imtidad/device'),
        (call) async => switch (call.method) {
          'manufacturer' => brand,
          'batteryOptimized' => true,
          'openBatterySettings' => () {
            opened++;
            return null;
          }(),
          _ => null,
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('imtidad/adhan'),
        (call) async => 0,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async => switch (call.method) {
          'pendingNotificationRequests' => <Object>[],
          _ => true,
        },
      );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(400, 3000);
      addTearDown(t.view.reset);
      late AppLocalizations l10n;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        prayerSettings = await PrayerSettings.open();
        reviewProgress = await ReviewProgress.open();
        await openLocalStores(
          await newDatabaseFactoryMemory().openDatabase('batterie-$brand.db'),
        );
        l10n = await AppLocalizations.delegate.load(const Locale('fr'));
      });
      await t.pumpWidget(
        const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotificationsScreen(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.notifCheckFix));
      await t.pumpAndSettle();
      final open = find.text(l10n.notifBatteryHonorOpen);
      expect(open, explains ? findsOneWidget : findsNothing);
      if (explains) {
        expect(opened, 0);
        expect(find.textContaining('Ne pas autoriser'), findsOneWidget);
        await t.tap(open);
        await t.pumpAndSettle();
      }
      expect(opened, 1);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
