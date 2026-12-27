import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/official_hijri.dart';
import '../app/settings.dart';
import '../app/usage_stats.dart';
import '../prayer/prayer_settings_screen.dart';
import '../challenges/laylat_qadr.dart';
import '../ramadan/ramadan_test_mode.dart';
import '../ramadan/ramadan_wird.dart';
import '../reminders/notifications_screen.dart';
import '../review/review_progress.dart';
import '../widget/home_widget_sync.dart';
import '../widget/widgets_screen.dart';
import 'sections_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([appSettings, reviewProgress, usageStats]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.settings)),
        body: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.tune),
              title: Text(l10n.mySections),
              subtitle: Text(l10n.mySectionsHelp),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SectionsScreen()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: Text(l10n.notificationsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificationsScreen(),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: Text(l10n.prayerSettings),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrayerSettingsScreen(),
                ),
              ),
            ),
            if (!HomeWidgetSync.hidden) ...[
              ListTile(
                leading: const Icon(Icons.widgets_outlined),
                title: Text(l10n.widgetsTitle),
                subtitle: Text(l10n.widgetsHelp),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const WidgetsScreen(),
                  ),
                ),
              ),
              const Divider(),
            ],
            ListTile(
              title: Text(
                l10n.language,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            RadioGroup<String?>(
              groupValue: appSettings.localeCode,
              onChanged: appSettings.setLocaleCode,
              child: Column(
                children: [
                  for (final (code, label) in [
                    (null, l10n.languageSystem),
                    ('ar', 'العربية'),
                    ('fr', 'Français'),
                    ('en', 'English'),
                  ])
                    RadioListTile<String?>(value: code, title: Text(label)),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              title: Text(
                l10n.hijriAdjust,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: ListenableBuilder(
                listenable: officialHijri,
                builder: (context, _) => Text(
                  officialHijri.lookup(DateTime.now()) == null
                      ? l10n.hijriAdjustHelp
                      : '${l10n.hijriAdjustHelp}\n${l10n.hijriOfficialActive}',
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<int>(
                segments: [
                  for (final d in [-2, -1, 0, 1, 2])
                    ButtonSegment(
                      value: d,
                      label: Text(d > 0 ? '+${l10n.days(d)}' : l10n.days(d)),
                    ),
                ],
                selected: {appSettings.hijriAdjust},
                onSelectionChanged: (s) => appSettings.setHijriAdjust(s.first),
              ),
            ),
            SwitchListTile(
              title: Text(l10n.ramadanDecor),
              subtitle: Text(l10n.ramadanDecorHelp),
              value: appSettings.ramadanDecor,
              onChanged: appSettings.setRamadanDecor,
            ),
            SwitchListTile(
              title: Text(l10n.keepScreenOn),
              subtitle: Text(l10n.keepScreenOnHelp),
              value: appSettings.keepScreenOn,
              onChanged: appSettings.setKeepScreenOn,
            ),
            if (usageStats.supported)
              SwitchListTile(
                title: Text(l10n.usageStats),
                subtitle: Text(l10n.usageStatsHelp),
                value: usageStats.consent ?? false,
                onChanged: usageStats.setConsent,
              ),
            // TEMPORAIRE : test de Ramadan hors Ramadan, à retirer après le
            // test (avec ramadan_test_mode.dart).
            // Réservé aux testeurs (reste visible si un test est en cours).
            if (reviewProgress.isTester || appSettings.testRamadanDay != null)
              const _RamadanTest(),
            const Divider(),
            ListTile(
              title: Text(
                l10n.nightMode,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text(l10n.themeSystem),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text(l10n.themeLight),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text(l10n.themeDark),
                  ),
                ],
                selected: {appSettings.themeMode},
                onSelectionChanged: (s) => appSettings.setThemeMode(s.first),
              ),
            ),
            ListTile(
              title: Text(
                l10n.textSize,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Slider(
              min: 0.8,
              max: 2,
              divisions: 12,
              value: appSettings.quranScale,
              onChanged: appSettings.setQuranScale,
            ),
          ],
        ),
      ),
    );
  }
}

/// TEMPORAIRE : simule un jour du prochain Ramadan pour essayer le wird de
/// Ramadan, le décor, la khatma de Ramadan et les dix dernières nuits.
class _RamadanTest extends StatelessWidget {
  const _RamadanTest();

  @override
  Widget build(BuildContext context) {
    final current = appSettings.testRamadanDay;
    final month = appSettings.testHijriMonth;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tester les événements (temporaire)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            "L'app fait comme si on était ce jour-là, et montre la fenêtre d'annonce de l'événement. "
            'Sur « Arrêt », le wird de Ramadan et les nuits cochées pendant le test sont effacés.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Arrêt'),
                selected: current == null,
                onSelected: (_) async {
                  if (current == null) return;
                  final year = currentRamadan()?.hYear;
                  await appSettings.setTestRamadanDay(null);
                  await ramadanWird.clearTest();
                  if (year != null) await qadrStore.clearTest(year);
                },
              ),
              for (final d in ramadanTestDays)
                ChoiceChip(
                  label: Text('Ramadan $d'),
                  selected: current == d && month == 9,
                  onSelected: (_) => appSettings.setTestRamadanDay(d),
                ),
              for (final d in dhulHijjaTestDays)
                ChoiceChip(
                  label: Text('Dhul-Hijja $d'),
                  selected: current == d && month == 12,
                  onSelected: (_) =>
                      appSettings.setTestRamadanDay(d, month: 12),
                ),
              for (final o in otherTestDays)
                ChoiceChip(
                  label: Text(o.label),
                  selected: current == o.day && month == o.month,
                  onSelected: (_) =>
                      appSettings.setTestRamadanDay(o.day, month: o.month),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
