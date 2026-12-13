import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/notifications_screen.dart';
import 'package:imtidad/src/reminders/sounds.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('on peut choisir un autre son pour les rappels', (tester) async {
    SharedPreferences.setMockInitialValues({});
    prayerSettings = await PrayerSettings.open();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: prayerSettings,
            builder: (context, _) => const ReminderSoundTile(section: 'adhkar'),
          ),
        ),
      ),
    );
    final l10n = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(find.text(l10n.soundCloche), findsOneWidget);
    for (final s in [ReminderSound.goutte, ReminderSound.silent]) {
      await tester.tap(find.byType(DropdownButton<ReminderSound>));
      await tester.pumpAndSettle();
      final label = s == ReminderSound.goutte
          ? l10n.soundGoutte
          : l10n.soundSilent;
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(prayerSettings.reminderSound('adhkar'), s);
      expect(find.text(label), findsOneWidget);
    }
    // Les autres sections gardent leur son.
    expect(prayerSettings.reminderSound('wird'), ReminderSound.cloche);
  });
}
