import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_store.dart';
import '../adhkar/adhkar_tab.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import 'dhul_hijja.dart';

/// Jour de Arafa, signalé dans la liste.
const arafaDay = 9;

/// Défi des dix premiers jours de Dhul-Hijja : pour chaque jour, les
/// adhkar du matin, du soir et le dhikr en plus, cochés d'après ce qui a
/// été fait dans l'onglet Adhkar. Aucun texte de dhikr ici.
class DhulHijjaScreen extends StatelessWidget {
  const DhulHijjaScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.challenges, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.challengeDhulHijja)),
      body: ListenableBuilder(
        listenable: Listenable.merge([adhkarStore, appSettings]),
        builder: (context, _) {
          final today = adhkarStore.today;
          final dates = dhulHijjaDates(today, appSettings.hijriAdjust);
          if (dates == null) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.dhulHijjaNotYet),
            );
          }
          final p = dhulHijjaProgress(adhkarStore, dates);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(l10n.dhulHijjaIntro),
              const SizedBox(height: 12),
              Text(
                l10n.challengeFastDays(p.read, p.total),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: p.ratio,
                  color: ImtidadColors.gold,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.favorite_border),
                    label: Text(l10n.qadrOpenAdhkar),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            Scaffold(appBar: AppBar(), body: const AdhkarTab()),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.touch_app_outlined),
                    label: Text(l10n.tasbihTitle),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TasbihScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < dates.length; i++)
                _DayCard(
                  number: i + 1,
                  day: dhulHijjaDay(adhkarStore, dates[i]),
                  today: today,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.number,
    required this.day,
    required this.today,
  });

  final int number;
  final DhulHijjaDay day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final current = day.date == today;
    final future = day.date.isAfter(today);
    Widget check(String label, bool done) => Chip(
      avatar: Icon(
        done ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 18,
        color: done ? ImtidadColors.gold : theme.colorScheme.outline,
      ),
      label: Text(label),
    );
    return Card(
      color: current ? theme.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  day.done ? Icons.check_circle : Icons.wb_sunny_outlined,
                  color: day.done
                      ? ImtidadColors.gold
                      : theme.colorScheme.outline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.dhulHijjaDate(number),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (current)
                  Text(l10n.periodToday, style: theme.textTheme.bodySmall)
                else if (number == arafaDay)
                  Text(l10n.dhulHijjaArafa, style: theme.textTheme.bodySmall),
              ],
            ),
            if (current && number == arafaDay)
              Text(l10n.dhulHijjaArafa, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            if (future)
              Text(l10n.dhulHijjaComing, style: theme.textTheme.bodySmall)
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  check(l10n.adhkarMorning, day.morning),
                  check(l10n.adhkarEvening, day.evening),
                  check(l10n.dhulHijjaMore, day.more),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
