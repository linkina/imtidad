import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../challenges/challenges_screen.dart';
import '../quran/text_tools.dart';
import '../siyam/siyam_store.dart';
import '../siyam/siyam_tab.dart';
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../prayer/city_picker_screen.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_settings_screen.dart';
import '../prayer/prayer_times.dart';
import '../prayer/qibla_screen.dart';
import '../quran/quran_repository.dart';
import '../reader/bookmarks_screen.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/verse_reader_screen.dart';
import '../wird/wird_store.dart';

/// Accueil : dates, ville, prochaine prière, heures du jour, résumé du jour
/// et raccourcis.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, this.clock});

  /// Horloge (tests).
  final DateTime Function()? clock;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  Timer? _timer;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final now = _now();
    return ListenableBuilder(
      listenable: Listenable.merge([prayerSettings, appSettings, wirdStore]),
      builder: (context, _) {
        final city = prayerSettings.city;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              now.hour >= 5 && now.hour < 12
                  ? l10n.greetingMorning
                  : l10n.greetingEvening,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            Text(
              '${DateFormat.yMMMMEEEEd(lang).format(now)} · '
              '${hijriDateLabel(now, lang, appSettings.hijriAdjust)}',
              style: theme.textTheme.bodyMedium,
            ),
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CityPickerScreen(),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: 4),
                    Text(city?.label(lang) ?? l10n.cityNone),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (city == null) const _NoCityCard() else _PrayerCard(now: now),
            const SizedBox(height: 8),
            _StatsCard(now: now),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: siyamStore,
              builder: (context, _) => Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.nightlight_outlined,
                    color: SectionColors.siyam,
                  ),
                  title: Text(
                    l10n.homeFasting(
                      siyamStore.fastsInMonth(now.year, now.month),
                      siyamStore.qadaRemaining,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          Scaffold(appBar: AppBar(), body: const SiyamTab()),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            HomeChallenges(now: now),
            const SizedBox(height: 8),
            const _Shortcuts(),
          ],
        );
      },
    );
  }
}

class _NoCityCard extends StatelessWidget {
  const _NoCityCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.cityNeeded),
            const SizedBox(height: 12),
            const LocateButton(),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CityPickerScreen(),
                ),
              ),
              child: Text(l10n.chooseCity),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final city = prayerSettings.city!;
    DayPrayers compute(DateTime d) =>
        computeWithSettings(city, d, prayerSettings);
    final today = compute(todayIn(city, now));
    final (next, at) = nextPrayer(city, now, compute);
    return Card(
      color: SectionColors.prayers,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.nextPrayer,
                        style: const TextStyle(color: ImtidadColors.lightGold),
                      ),
                      Text(
                        '${prayerLabel(l10n, next)}  ${hhmm(at)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        l10n.prayerIn(remaining(l10n, at.difference(now))),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.prayerSettings,
                  color: ImtidadColors.lightGold,
                  icon: const Icon(Icons.tune),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PrayerSettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final p in PrayerName.values)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: p == next && at.day == today[p].day
                            ? const Color(0x33E9C46A)
                            : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Text(
                            prayerLabel(l10n, p),
                            style: const TextStyle(
                              color: ImtidadColors.lightGold,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hhmm(today[p]),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Statistiques de lecture : semaine, période, tuiles.
class _StatsCard extends StatefulWidget {
  const _StatsCard({required this.now});

  final DateTime now;

  @override
  State<_StatsCard> createState() => _StatsCardState();
}

class _StatsCardState extends State<_StatsCard> {
  StatsPeriod _period = StatsPeriod.today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final loc = MaterialLocalizations.of(context);
    final now = widget.now;
    final today = DateTime(now.year, now.month, now.day);
    // Semaine en cours, à partir du premier jour de la semaine local.
    final first = loc.firstDayOfWeekIndex; // 0 = dimanche
    final offset = (today.weekday % 7 - first + 7) % 7;
    final start = today.subtract(Duration(days: offset));
    final t = wirdStore.totals(_period);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 7; i++)
                  _DayDot(
                    label: loc.narrowWeekdays[(first + i) % 7],
                    done: wirdStore.reachedOn(start.add(Duration(days: i))),
                    today: start.add(Duration(days: i)) == today,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.wirdStreak(wirdStore.streak),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.wirdLine(
                      formatAmount(wirdStore.todayAmount),
                      formatAmount(wirdStore.amount),
                      unitLabel(l10n, wirdStore.unit),
                    ),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => openWird(context),
                  child: Text(l10n.read),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: wirdStore.todayRatio,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 16),
            SegmentedButton<StatsPeriod>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: StatsPeriod.today,
                  label: Text(l10n.periodToday),
                ),
                ButtonSegment(
                  value: StatsPeriod.week,
                  label: Text(l10n.periodWeek),
                ),
                ButtonSegment(
                  value: StatsPeriod.month,
                  label: Text(l10n.periodMonth),
                ),
                ButtonSegment(
                  value: StatsPeriod.all,
                  label: Text(l10n.periodAll),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.9,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                StatTile(
                  Icons.format_list_numbered,
                  l10n.statVerses,
                  '${t.verses}',
                  color: SectionColors.wird,
                ),
                StatTile(
                  Icons.menu_book,
                  l10n.statPages,
                  formatAmount(t.pages),
                  color: SectionColors.wird,
                ),
                StatTile(
                  Icons.timer_outlined,
                  l10n.statTime,
                  formatDuration(l10n, Duration(seconds: t.seconds)),
                  color: SectionColors.wird,
                ),
                StatTile(
                  Icons.star_outline,
                  l10n.statHasanat,
                  compactCount(
                    t.hasanat,
                    Localizations.localeOf(context).languageCode,
                  ),
                  color: SectionColors.wird,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.hasanatNote,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// « 2 h 05 » ou « 12 min ».
String formatDuration(AppLocalizations l10n, Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0
      ? l10n.durationHM(h, m.toString().padLeft(2, '0'))
      : l10n.durationM(m);
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.done, required this.today});

  final String label;
  final bool done;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? ImtidadColors.emerald : null,
        border: Border.all(
          color: today ? ImtidadColors.gold : theme.colorScheme.outlineVariant,
          width: today ? 2.5 : 1,
        ),
      ),
      child: done
          ? const Icon(Icons.check, size: 18, color: Colors.white)
          : Text(label, style: theme.textTheme.labelMedium),
    );
  }
}

/// Tuile encadrée : icône dorée, valeur, libellé.
class StatTile extends StatelessWidget {
  const StatTile(
    this.icon,
    this.label,
    this.value, {
    super.key,
    this.color = ImtidadColors.gold,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void push(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    Future<void> bookmarks() async {
      final riwaya = appSettings.riwaya;
      final text = await quranRepository.load(riwaya);
      if (!context.mounted) return;
      final index = await Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) => BookmarksScreen(riwaya: riwaya, text: text),
        ),
      );
      if (index == null || !context.mounted) return;
      push(
        MushafReaderScreen(
          riwaya: riwaya,
          mode: ReaderMode.free,
          initialVerseIndex: index,
        ),
      );
    }

    final items = <(IconData, String, VoidCallback?, Color)>[
      (
        Icons.auto_stories,
        l10n.fullQuran,
        () => openQuranReader(context),
        SectionColors.coran,
      ),
      (
        Icons.track_changes,
        l10n.wirdContinue,
        () => openWird(context),
        SectionColors.wird,
      ),
      (
        Icons.bookmarks_outlined,
        l10n.bookmarks,
        bookmarks,
        SectionColors.coran,
      ),
      (
        Icons.explore_outlined,
        l10n.qibla,
        () => push(const QiblaScreen()),
        SectionColors.prayers,
      ),
      (
        Icons.radio_button_checked,
        '${l10n.tabAdhkar} · ${l10n.onbSoon}',
        null,
        SectionColors.adhkar,
      ),
      (
        Icons.nightlight_outlined,
        l10n.tabSiyam,
        () => push(Scaffold(appBar: AppBar(), body: const SiyamTab())),
        SectionColors.siyam,
      ),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.1,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final (icon, label, onTap, color) in items)
          Card(
            margin: EdgeInsets.zero,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Opacity(
                opacity: onTap == null ? 0.45 : 1,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: color, size: 30),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
