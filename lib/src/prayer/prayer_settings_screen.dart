import 'package:adhan_dart/adhan_dart.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'city_picker_screen.dart';
import 'prayer_labels.dart';
import 'prayer_notifications.dart';
import 'prayer_settings.dart';

class PrayerSettingsScreen extends StatelessWidget {
  const PrayerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.prayerSettings)),
      body: ListenableBuilder(
        listenable: prayerSettings,
        builder: (context, _) {
          final s = prayerSettings;
          final auto = methodForCountry(s.city?.country ?? '');
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(l10n.city),
                subtitle: Text(s.city?.label(lang) ?? l10n.cityNone),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CityPickerScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.calculate_outlined),
                title: Text(l10n.method),
                subtitle: DropdownButton<CalculationMethod?>(
                  isExpanded: true,
                  value: s.chosenMethod,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(l10n.methodAuto(methodLabel(l10n, auto))),
                    ),
                    for (final m in selectableMethods)
                      DropdownMenuItem(
                        value: m,
                        child: Text(
                          methodLabel(l10n, m),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: s.setMethod,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.wb_twilight),
                title: Text(l10n.madhabAsr),
                subtitle: SegmentedButton<Madhab>(
                  segments: [
                    ButtonSegment(
                      value: Madhab.shafi,
                      label: Text(l10n.madhabStandard),
                    ),
                    ButtonSegment(
                      value: Madhab.hanafi,
                      label: Text(l10n.madhabHanafi),
                    ),
                  ],
                  selected: {s.madhab},
                  onSelectionChanged: (v) => s.setMadhab(v.first),
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  l10n.prayerAdjustments,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final p in PrayerName.values)
                ListTile(
                  title: Text(prayerLabel(l10n, p)),
                  subtitle: p == PrayerName.sunrise
                      ? null
                      : Row(
                          children: [
                            Text(l10n.prayerNotify),
                            Switch(
                              value: s.notifies(p),
                              onChanged: PrayerNotifications.supported
                                  ? (v) => s.setNotifies(p, v)
                                  : null,
                            ),
                          ],
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () =>
                            s.setAdjustment(p, s.adjustment(p) - 1),
                      ),
                      SizedBox(
                        width: 56,
                        child: Text(
                          l10n.minutesShort(s.adjustment(p)),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () =>
                            s.setAdjustment(p, s.adjustment(p) + 1),
                      ),
                    ],
                  ),
                ),
              if (!PrayerNotifications.supported)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.notificationsAndroidOnly,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
