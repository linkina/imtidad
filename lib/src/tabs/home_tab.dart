import 'dart:async';

import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../challenges/challenges_screen.dart';
import '../quran/text_tools.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_session_screen.dart';
import '../adhkar/adhkar_store.dart';
import '../adhkar/adhkar_tab.dart';
import '../groups/groups_screen.dart';
import '../groups/groups_store.dart';
import '../hifz/hifz_store.dart';
import '../hifz/hifz_tab.dart';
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
      listenable: Listenable.merge([
        groupsStore,
        prayerSettings,
        appSettings,
        wirdStore,
        siyamStore,
        hifzStore,
        adhkarStore,
      ]),
      builder: (context, _) {
        final city = prayerSettings.city;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    now.hour >= 5 && now.hour < 12
                        ? l10n.greetingMorning
                        : l10n.greetingEvening,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.cardTheme.color,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Text(
                    latinDigits(DateFormat.MMMEd(lang).format(now)),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CityPickerScreen(),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${city?.label(lang) ?? l10n.cityNone}${lang == 'ar' ? '، ' : ' · '}'
                        '${hijriDateLabel(now, lang, appSettings.hijriAdjust)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (city == null) const _NoCityCard() else _PrayerCard(now: now),
            const SizedBox(height: 8),
            const _WirdHero(),
            const SizedBox(height: 8),
            _StreakCard(now: now),
            const SizedBox(height: 8),
            const _HifzHomeCard(),
            const SizedBox(height: 8),
            _AdhkarHomeCard(now: now),
            const SizedBox(height: 8),
            const _GroupsHomeCard(),
            const SizedBox(height: 16),
            HomeChallenges(now: now),
            const SizedBox(height: 16),
            _Shortcuts(now: now),
            const SizedBox(height: 16),
            _SectionTitle(l10n.myStats),
            const SizedBox(height: 8),
            const _StatsCard(),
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
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const TintedIcon(Icons.mosque_outlined, SectionColors.prayers),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.nextPrayerLine(prayerLabel(l10n, next), hhmm(at)),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        l10n.prayerIn(remaining(l10n, at.difference(now))),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.prayerSettings,
                  color: theme.colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.tune),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PrayerSettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final p in PrayerName.values)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final isNext = p == next && at.day == today[p].day;
                        final color = isNext
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant;
                        return Column(
                          children: [
                            Text(
                              prayerLabel(l10n, p),
                              style: TextStyle(color: color, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hhmm(today[p]),
                              style: TextStyle(
                                color: isNext
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      },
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

/// Grande carte verte : wird du jour, progression et bouton principal.
class _WirdHero extends StatelessWidget {
  const _WirdHero();

  @override
  // Écoute elle-même le wird : un widget const n'est pas reconstruit par
  // l'Accueil, et la position ou les chiffres restaient anciens.
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([wirdStore, appSettings]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ratio = wirdStore.todayRatio;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [StyleColors.heroStart, StyleColors.heroEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: StyleColors.heroEnd.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.wirdTodayTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          _WirdPosition(
            riwaya: appSettings.riwaya,
            pos: wirdStore.position(appSettings.riwaya),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              color: Colors.white,
              backgroundColor: Colors.white30,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ratio >= 1
                ? l10n.wirdGoalReached
                : l10n.wirdGoalPercent((ratio * 100).floor()),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: StyleColors.heroEnd,
              minimumSize: const Size(0, 50),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.wirdContinue),
            onPressed: () => openWird(context),
          ),
        ],
      ),
    );
  }
}

/// Endroit du Coran où la lecture du wird s'est arrêtée : titre officiel
/// de la sourate (tel qu'il figure dans le document du Complexe) et verset.
class _WirdPosition extends StatelessWidget {
  const _WirdPosition({required this.riwaya, required this.pos});

  final Riwaya riwaya;
  final int pos;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: quranRepository.load(riwaya),
      builder: (context, snapshot) {
        final text = snapshot.data;
        if (text == null) return const SizedBox(height: 40);
        final verse = text.allVerses[pos.clamp(0, text.allVerses.length - 1)];
        final sura = text.suras[verse.sura - 1];
        return Row(
          children: [
            Text(
              '${pos == 0 ? l10n.wirdStartAt : l10n.wirdStoppedAt} : ',
              style: const TextStyle(color: Colors.white),
            ),
            Flexible(
              child: Text(
                sura.headers.isNotEmpty ? sura.headers.first : '${sura.number}',
                textDirection: TextDirection.rtl,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: riwaya.fontFamily,
                  fontSize: 20,
                  color: Colors.white,
                  height: 1.6,
                ),
              ),
            ),
            Text(
              ' · ${l10n.wirdVerseN(verse.number)}',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        );
      },
    );
  }
}

/// Hifz du jour : ce qu'il reste à apprendre et à réviser.
class _HifzHomeCard extends StatelessWidget {
  const _HifzHomeCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hifzStore, appSettings]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final riwaya = appSettings.riwaya;
    return FutureBuilder(
      future: quranRepository.load(riwaya),
      builder: (context, snapshot) {
        final text = snapshot.data;
        final String sub;
        if (!hifzStore.isSetUp(riwaya)) {
          sub = l10n.hifzNotSetUpHome;
        } else if (text == null) {
          sub = '';
        } else {
          final plan = hifzStore.plan(riwaya, text);
          sub = plan.isEmpty
              ? l10n.hifzPlanDone
              : l10n.homeHifzLine(plan.sabaq.length, plan.reviewCount);
        }
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: const TintedIcon(
              Icons.psychology_outlined,
              SectionColors.hifz,
            ),
            title: Text(
              l10n.hifzToday,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(sub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    Scaffold(appBar: AppBar(), body: const HifzTab()),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Adhkar du matin ou du soir, selon l'heure.
class _AdhkarHomeCard extends StatelessWidget {
  const _AdhkarHomeCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final m = currentMoment(now);
    return FutureBuilder(
      future: AdhkarData.load(),
      builder: (context, snapshot) {
        final items = snapshot.data?.forMoment(m) ?? const <Dhikr>[];
        final done = adhkarStore.done(adhkarStore.today, m);
        final n = adhkarStore.doneCount(m, items);
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: TintedIcon(
              m == AdhkarMoment.morning
                  ? Icons.wb_sunny_outlined
                  : Icons.nights_stay_outlined,
              SectionColors.adhkar,
            ),
            title: Text(
              momentTitle(l10n, m),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              done
                  ? l10n.adhkarCompleted
                  : n == 0
                  ? l10n.adhkarCount(items.length)
                  : l10n.adhkarDoneOf(n, items.length),
            ),
            trailing: Icon(
              done ? Icons.check_circle : Icons.chevron_right,
              color: done ? SectionColors.adhkar : null,
            ),
            onTap: () => openAdhkarSession(context, m),
          ),
        );
      },
    );
  }
}

/// Khatma de groupe : parts à lire (d'après le dernier état reçu), ou
/// invitation à créer un cercle.
class _GroupsHomeCard extends StatelessWidget {
  const _GroupsHomeCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: groupsStore,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pending = groupsStore.pending;
    final String sub;
    if (pending.isNotEmpty) {
      sub = l10n.groupsHomePending(
        pending.map((p) => itemLabel(l10n, p.item)).join(', '),
      );
    } else if (groupsStore.joinedOnce) {
      sub = l10n.groupsHomeAllDone;
    } else {
      sub = l10n.groupsHomeNone;
    }
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: const TintedIcon(Icons.groups, SectionColors.groups),
        title: Text(
          l10n.groupsHomeTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openGroups(context),
      ),
    );
  }
}

/// Série de jours et points de la semaine.
class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final loc = MaterialLocalizations.of(context);
    final today = DateTime(now.year, now.month, now.day);
    // Semaine en cours, à partir du premier jour de la semaine local.
    final first = loc.firstDayOfWeekIndex; // 0 = dimanche
    final offset = (today.weekday % 7 - first + 7) % 7;
    final start = today.subtract(Duration(days: offset));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const TintedIcon(
                  Icons.local_fire_department,
                  SectionColors.streak,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.streakLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      l10n.streakDays(wirdStore.streak),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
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
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.bold),
  );
}

/// Icône de section sur un carré teinté de sa couleur.
class TintedIcon extends StatelessWidget {
  const TintedIcon(this.icon, this.color, {super.key, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tint(color, Theme.of(context).brightness),
      borderRadius: BorderRadius.circular(size * 0.28),
    ),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

/// Statistiques de lecture par période, en tuiles.
class _StatsCard extends StatefulWidget {
  const _StatsCard();

  @override
  State<_StatsCard> createState() => _StatsCardState();
}

class _StatsCardState extends State<_StatsCard> {
  StatsPeriod _period = StatsPeriod.today;

  @override
  // Écoute elle-même le wird : un widget const n'est pas reconstruit par
  // l'Accueil, et la position ou les chiffres restaient anciens.
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([wirdStore, appSettings]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final t = wirdStore.totals(_period);
    final lang = Localizations.localeOf(context).languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<StatsPeriod>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: StatsPeriod.today,
              label: Text(l10n.periodToday, softWrap: false),
            ),
            ButtonSegment(
              value: StatsPeriod.week,
              label: Text(l10n.periodWeek, softWrap: false),
            ),
            ButtonSegment(
              value: StatsPeriod.month,
              label: Text(l10n.periodMonth, softWrap: false),
            ),
            ButtonSegment(
              value: StatsPeriod.all,
              label: Text(l10n.periodAll, softWrap: false),
            ),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
        const SizedBox(height: 10),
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
              formatRead(t.pages, WirdUnit.pages),
              color: SectionColors.coran,
            ),
            StatTile(
              Icons.timer_outlined,
              l10n.statTime,
              formatDuration(l10n, Duration(seconds: t.seconds)),
              color: SectionColors.qibla,
            ),
            StatTile(
              Icons.star_rounded,
              l10n.statHasanat,
              compactCount(t.hasanat, lang),
              color: SectionColors.streak,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.hasanatNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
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
        color: done
            ? theme.colorScheme.primary
            : (today ? null : theme.colorScheme.outline),
        border: today && !done
            ? Border.all(color: ImtidadColors.gold, width: 2.5)
            : null,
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
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        children: [
          TintedIcon(icon, color, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.15,
                  ),
                  maxLines: 2,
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
  const _Shortcuts({required this.now});

  final DateTime now;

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

    final items = <(IconData, String, String, VoidCallback?, Color)>[
      (
        Icons.auto_stories,
        l10n.fullQuran,
        l10n.readerModeFree,
        () => openQuranReader(context),
        SectionColors.coran,
      ),
      (
        Icons.track_changes,
        l10n.quickWird,
        wirdStore.versePerVerse ? l10n.displayVerse : l10n.displayPage,
        () => openWird(context),
        SectionColors.wird,
      ),
      (
        Icons.bookmark,
        l10n.bookmarks,
        l10n.quickBookmarksSub,
        bookmarks,
        SectionColors.bookmarks,
      ),
      (
        Icons.explore_outlined,
        l10n.qibla,
        l10n.quickQiblaSub,
        () => push(const QiblaScreen()),
        SectionColors.qibla,
      ),
      (
        Icons.nightlight_round,
        l10n.tabSiyam,
        l10n.siyamFastsThisMonth(siyamStore.fastsInMonth(now.year, now.month)),
        () => push(Scaffold(appBar: AppBar(), body: const SiyamTab())),
        SectionColors.siyam,
      ),
      (
        Icons.touch_app_outlined,
        l10n.tasbihTitle,
        l10n.tasbihSub,
        () => push(const TasbihScreen()),
        SectionColors.adhkar,
      ),
      (
        Icons.mic_none,
        l10n.hifzTasmi3Card,
        l10n.quickTasmi3Sub,
        () async {
          final riwaya = appSettings.riwaya;
          final text = await quranRepository.load(riwaya);
          if (context.mounted) {
            await openHifzMode(context, riwaya, text, tasmi3: true);
          }
        },
        SectionColors.hifz,
      ),
      (
        Icons.groups_outlined,
        l10n.groupsTitle,
        l10n.quickGroupsSub,
        () => openGroups(context),
        SectionColors.groups,
      ),
    ];
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.35,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final (icon, label, sub, onTap, color) in items)
          Card(
            margin: EdgeInsets.zero,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Opacity(
                opacity: onTap == null ? 0.5 : 1,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TintedIcon(icon, color),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        sub,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
