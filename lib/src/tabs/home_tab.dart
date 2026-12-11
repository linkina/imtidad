import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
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
            _SummaryCard(),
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
      color: ImtidadColors.emerald,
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

class _SummaryCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: wirdStore.todayRatio,
                    strokeWidth: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                  Center(
                    child: Text('${(wirdStore.todayRatio * 100).round()}%'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.todaySummary, style: theme.textTheme.titleMedium),
                  Text(
                    l10n.wirdLine(
                      formatAmount(wirdStore.todayAmount),
                      formatAmount(wirdStore.amount),
                      unitLabel(l10n, wirdStore.unit),
                    ),
                  ),
                  Text(
                    l10n.hasanatTodayShort(wirdStore.today.hasanat),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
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

    final items = <(IconData, String, VoidCallback?)>[
      (Icons.auto_stories, l10n.fullQuran, () => openQuranReader(context)),
      (
        Icons.track_changes,
        l10n.wirdContinue,
        () => push(
          MushafReaderScreen(riwaya: appSettings.riwaya, mode: ReaderMode.wird),
        ),
      ),
      (Icons.bookmarks_outlined, l10n.bookmarks, bookmarks),
      (Icons.explore_outlined, l10n.qibla, () => push(const QiblaScreen())),
      (Icons.radio_button_checked, '${l10n.tabAdhkar} · ${l10n.onbSoon}', null),
      (Icons.nightlight_outlined, '${l10n.tabSiyam} · ${l10n.onbSoon}', null),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.1,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final (icon, label, onTap) in items)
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
                      Icon(icon, color: ImtidadColors.gold, size: 30),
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
