import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../app/hijri_date.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';
import '../prayer/city_picker_screen.dart';
import '../prayer/prayer_settings.dart';
import '../tabs/home_tab.dart';
import 'siyam_store.dart';

String fastKindLabel(AppLocalizations l10n, FastKind k) => switch (k) {
  FastKind.ramadan => l10n.fastRamadan,
  FastKind.qada => l10n.fastQada,
  FastKind.bid => l10n.fastBid,
  FastKind.mondayThursday => l10n.fastMondayThursday,
  FastKind.voluntary => l10n.fastVoluntary,
};

Color fastKindColor(FastKind k) => switch (k) {
  FastKind.ramadan => const Color(0xFF8A3F22),
  FastKind.qada => ImtidadColors.deepGold,
  _ => SectionColors.siyam,
};

/// Onglet Siyam : jour du jour, calendrier du mois, statistiques, qada,
/// rappels et défis du jeûne.
class SiyamTab extends StatefulWidget {
  const SiyamTab({super.key});

  @override
  State<SiyamTab> createState() => _SiyamTabState();
}

class _SiyamTabState extends State<SiyamTab> {
  late DateTime _month = DateTime(
    siyamStore.today.year,
    siyamStore.today.month,
  );

  int get _adjust => appSettings.hijriAdjust;

  Future<void> _dayActions(DateTime day) async {
    final l10n = AppLocalizations.of(context);
    if (day.isAfter(siyamStore.today)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.siyamFuture)));
      return;
    }
    final suggested = suggestedKind(day, _adjust);
    final current = siyamStore.kindOn(day);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                latinDigits(
                  DateFormat.yMMMMEEEEd(
                    Localizations.localeOf(context).languageCode,
                  ).format(day),
                ),
              ),
              subtitle: Text(fastKindLabel(l10n, suggested)),
            ),
            if (current != suggested)
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(l10n.siyamMarkAs(fastKindLabel(l10n, suggested))),
                onTap: () => Navigator.pop(context, 'suggested'),
              ),
            if (suggested != FastKind.ramadan && current != FastKind.qada)
              ListTile(
                leading: const Icon(Icons.replay),
                title: Text(l10n.siyamMarkQada),
                onTap: () => Navigator.pop(context, 'qada'),
              ),
            if (current != null)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: Text(l10n.siyamUnmark),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    switch (choice) {
      case 'suggested':
        await siyamStore.markFast(day, suggested);
      case 'qada':
        await siyamStore.markFast(day, FastKind.qada);
      case 'remove':
        await siyamStore.unmarkFast(day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([siyamStore, appSettings, prayerSettings]),
      builder: (context, _) {
        final today = siyamStore.today;
        final todayKind = suggestedKind(today, _adjust);
        final fastedToday = siyamStore.kindOn(today);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.tabSiyam,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: SectionColors.siyam,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.siyamTodayKind(fastKindLabel(l10n, todayKind)),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (fastedToday == null)
                      FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: Text(l10n.siyamFastedToday),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: SectionColors.siyam,
                        ),
                        onPressed: () => siyamStore.markFast(today, todayKind),
                      )
                    else
                      OutlinedButton.icon(
                        icon: const Icon(
                          Icons.check_circle,
                          color: ImtidadColors.gold,
                        ),
                        label: Text(
                          l10n.siyamFastedDone(
                            fastKindLabel(l10n, fastedToday),
                          ),
                        ),
                        onPressed: () => _dayActions(today),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _MonthCalendar(
              month: _month,
              adjust: _adjust,
              onMonth: (m) => setState(() => _month = m),
              onDay: _dayActions,
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.9,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              children: [
                StatTile(
                  Icons.calendar_month,
                  l10n.siyamStatMonth,
                  '${siyamStore.fastsInMonth(today.year, today.month)}',
                  color: SectionColors.siyam,
                ),
                StatTile(
                  Icons.event_available,
                  l10n.siyamStatTotal,
                  '${siyamStore.totalFasts}',
                  color: SectionColors.siyam,
                ),
                StatTile(
                  Icons.local_fire_department_outlined,
                  l10n.siyamStatStreak,
                  '${siyamStore.mondayThursdayStreak}',
                  color: SectionColors.siyam,
                ),
                StatTile(
                  Icons.nightlight_round,
                  l10n.siyamStatRamadan,
                  '${siyamStore.ramadanFasts(_adjust)}',
                  color: SectionColors.siyam,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const _QadaCard(),
            const _RemindersCard(),
            const SizedBox(height: 24),
            Text(l10n.challengesSiyam, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const ChallengesLink(tab: ChallengeTab.siyam),
          ],
        );
      },
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.adjust,
    required this.onMonth,
    required this.onDay,
  });

  final DateTime month;
  final int adjust;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final material = MaterialLocalizations.of(context);
    final firstDow = material.firstDayOfWeekIndex; // 0 = dimanche
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final offset = (first.weekday % 7 - firstDow) % 7;
    final today = siyamStore.today;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(rtl ? Icons.chevron_right : Icons.chevron_left),
                  onPressed: () =>
                      onMonth(DateTime(month.year, month.month - 1)),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        latinDigits(DateFormat.yMMMM(lang).format(month)),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        l10n.siyamFastsThisMonth(
                          siyamStore.fastsInMonth(month.year, month.month),
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(rtl ? Icons.chevron_left : Icons.chevron_right),
                  onPressed: () =>
                      onMonth(DateTime(month.year, month.month + 1)),
                ),
              ],
            ),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        material.narrowWeekdays[(firstDow + i) % 7],
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.95,
              children: [
                for (var i = 0; i < offset; i++) const SizedBox(),
                for (var d = 1; d <= daysInMonth; d++)
                  _DayCell(
                    day: DateTime(month.year, month.month, d),
                    adjust: adjust,
                    today: today,
                    onTap: onDay,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                _Legend(color: SectionColors.siyam, label: l10n.siyamFasted),
                _Legend(color: ImtidadColors.deepGold, label: l10n.fastQada),
                _Legend(
                  color: SectionColors.siyam,
                  label: l10n.siyamSuggested,
                  outlined: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.adjust,
    required this.today,
    required this.onTap,
  });

  final DateTime day;
  final int adjust;
  final DateTime today;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = siyamStore.kindOn(day);
    final h = hijriOf(day, adjust);
    final suggested =
        kind == null && (isWhiteDay(h) || isMondayOrThursday(day));
    final isToday = day == today;
    final filled = kind != null;
    final fg = filled ? Colors.white : theme.colorScheme.onSurface;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onTap(day),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: filled ? fastKindColor(kind) : null,
          borderRadius: BorderRadius.circular(10),
          border: isToday
              ? Border.all(color: ImtidadColors.gold, width: 2.5)
              : suggested
              ? Border.all(color: SectionColors.siyam.withValues(alpha: 0.6))
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${h.hDay}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg.withValues(alpha: 0.7),
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    this.outlined = false,
  });

  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: outlined ? null : color,
          border: outlined ? Border.all(color: color) : null,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class _QadaCard extends StatelessWidget {
  const _QadaCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final n = siyamStore.qadaRemaining;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.replay, color: ImtidadColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.siyamQadaTitle, style: theme.textTheme.titleSmall),
                  Text(
                    l10n.siyamQadaDone(siyamStore.qadaDone),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: n > 0 ? () => siyamStore.setQada(n - 1) : null,
            ),
            Text('$n', style: theme.textTheme.headlineSmall),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => siyamStore.setQada(n + 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemindersCard extends StatelessWidget {
  const _RemindersCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final any = siyamStore.remindMondayThursday || siyamStore.remindWhiteDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                l10n.siyamReminders,
                style: theme.textTheme.titleSmall,
              ),
            ),
            SwitchListTile(
              title: Text(l10n.siyamRemindMT),
              value: siyamStore.remindMondayThursday,
              onChanged: (v) => siyamStore.setReminders(mondayThursday: v),
            ),
            SwitchListTile(
              title: Text(l10n.siyamRemindBid),
              value: siyamStore.remindWhiteDays,
              onChanged: (v) => siyamStore.setReminders(whiteDays: v),
            ),
            if (any)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<ReminderTime>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ReminderTime.eve,
                      label: Text(l10n.siyamRemindEve),
                    ),
                    ButtonSegment(
                      value: ReminderTime.suhoor,
                      label: Text(l10n.siyamRemindSuhoor),
                    ),
                    ButtonSegment(
                      value: ReminderTime.both,
                      label: Text(l10n.siyamRemindBoth),
                    ),
                  ],
                  selected: {siyamStore.reminderTime},
                  onSelectionChanged: (s) =>
                      siyamStore.setReminders(time: s.first),
                ),
              ),
            if (any && prayerSettings.city == null)
              ListTile(
                leading: const Icon(Icons.location_off_outlined),
                title: Text(l10n.siyamRemindNeedCity),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CityPickerScreen(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
