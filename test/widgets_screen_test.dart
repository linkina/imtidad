import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:imtidad/src/widget/widgets_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  testWidgets('Widgets : aperçus, options et objectifs', (t) async {
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      prayerSettings = await PrayerSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('widgets.db'),
      );
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WidgetsScreen(clock: () => DateTime(2026, 12, 13, 10)),
      ),
    );
    await t.pump();

    expect(find.text('Prière'), findsOneWidget);
    expect(find.text('Ma journée'), findsOneWidget);
    // Sans ville, les aperçus le disent.
    expect(find.text('Aucune ville choisie'), findsWidgets);

    final list = find.byType(Scrollable).first;
    final streak = find.widgetWithText(SwitchListTile, 'Série');
    await t.scrollUntilVisible(streak, 200, scrollable: list);
    await t.ensureVisible(streak);
    await t.pump();
    await t.tap(streak);
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
    expect(appSettings.widgetOption('streak'), isFalse);

    await t.scrollUntilVisible(find.byType(TextField), 300, scrollable: list);
    await t.ensureVisible(find.byType(TextField));
    await t.pump();
    await t.enterText(find.byType(TextField), 'Sadaqa');
    await t.tap(find.byTooltip('Ajouter un objectif'));
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
    expect(appSettings.widgetGoals.single.$2, 'Sadaqa');
    expect(find.text('Sadaqa'), findsWidgets);
  });
}
