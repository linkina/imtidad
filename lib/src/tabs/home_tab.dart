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
            const SizedBox(height: 10),
            const _WirdHero(),
            const SizedBox(height: 10),
            _QuickStats(now: now),
            const SizedBox(height: 10),
            if (city == null) const _NoCityCard() else _PrayerCard(now: now),
            const SizedBox(height: 10),
            const _HifzHomeCard(),
            const SizedBox(height: 8),
            const _GroupsHomeCard(),
            const SizedBox(height: 18),
            HomeChallenges(now: now),
            const SizedBox(height: 18),
            _SectionTitle(l10n.quickAccess),
            const SizedBox(height: 10),
            _Shortcuts(now: now),
            const SizedBox(height: 18),
            _SectionTitle(l10n.myStats),
            const SizedBox(height: 10),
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
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const TintedIcon(
                  Icons.mosque_outlined,
                  SectionColors.prayers,
                  size: 32,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.nextPrayerLine(prayerLabel(l10n, next), hhmm(at)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // Temps écoulé depuis la prière précédente, puis
                      // temps restant avant la suivante.
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: prayerProgress(compute, today, at, now),
                                minHeight: 5,
                                color: SectionColors.prayers,
                                backgroundColor: tint(
                                  SectionColors.prayers,
                                  theme.brightness,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            remaining(l10n, at.difference(now)),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.prayerSettings,
                  color: muted,
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  icon: const Icon(Icons.tune),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PrayerSettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Row(
                children: [
                  for (final p in PrayerName.values)
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final isNext = p == next && at.day == today[p].day;
                          final color = isNext
                              ? theme.colorScheme.primary
                              : muted;
                          return Column(
                            children: [
                              Text(
                                prayerLabel(l10n, p),
                                style: TextStyle(color: color, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                hhmm(today[p]),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isNext
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurface,
                                  fontWeight: isNext
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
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

/// Part écoulée (0 à 1) entre la prière précédente (hors lever du
/// soleil, quitte à prendre l'Isha de la veille) et la prochaine, à [next].
@visibleForTesting
double prayerProgress(
  DayPrayers Function(DateTime day) compute,
  DayPrayers today,
  DateTime next,
  DateTime now,
) {
  DateTime? previous;
  for (final d in [
    compute(today.date.subtract(const Duration(days: 1))),
    today,
  ]) {
    for (final p in PrayerName.values) {
      if (p == PrayerName.sunrise) continue;
      final t = d[p];
      if (!t.isAfter(now) && (previous == null || t.isAfter(previous))) {
        previous = t;
      }
    }
  }
  if (previous == null) return 0;
  final total = next.difference(previous).inSeconds;
  if (total <= 0) return 1;
  return (now.difference(previous).inSeconds / total).clamp(0, 1).toDouble();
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
    final reached = ratio >= 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [StyleColors.heroStart, StyleColors.heroEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: StyleColors.heroEnd.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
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
                      l10n.wirdTodayTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    _WirdPosition(
                      riwaya: appSettings.riwaya,
                      pos: wirdStore.position(appSettings.riwaya),
                    ),
                    Text(
                      reached
                          ? l10n.wirdGoalReached
                          : l10n.wirdGoalPercent((ratio * 100).floor()),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _WirdRing(ratio: ratio),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ImtidadColors.lightGold,
              foregroundColor: const Color(0xFF3B2A05),
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontSize: 15,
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

/// Anneau de progression du wird du jour, avec le pourcentage au centre.
class _WirdRing extends StatelessWidget {
  const _WirdRing({required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 64,
    height: 64,
    child: Stack(
      fit: StackFit.expand,
      children: [
        CircularProgressIndicator(
          value: ratio.clamp(0, 1).toDouble(),
          strokeWidth: 6,
          strokeCap: StrokeCap.round,
          color: ImtidadColors.lightGold,
          backgroundColor: Colors.white24,
        ),
        Center(
          child: ratio >= 1
              ? const Icon(Icons.check, color: Colors.white, size: 28)
              : Text(
                  '${(ratio * 100).floor()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
        ),
      ],
    ),
  );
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
                  fontSize: 18,
                  color: Colors.white,
                  height: 1.5,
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
        return _HomeBanner(
          icon: Icons.psychology_outlined,
          color: SectionColors.hifz,
          title: l10n.hifzToday,
          subtitle: sub,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(appBar: AppBar(), body: const HifzTab()),
            ),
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
    return _HomeBanner(
      icon: Icons.groups,
      color: SectionColors.groups,
      title: l10n.groupsHomeTitle,
      subtitle: sub,
      onTap: () => openGroups(context),
    );
  }
}

/// Bandeau fin : icône, titre, une ligne de détail, flèche.
class _HomeBanner extends StatelessWidget {
  const _HomeBanner({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              TintedIcon(icon, color, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trois vignettes : série (avec les jours de la semaine), versets lus
/// aujourd'hui, adhkar du moment.
class _QuickStats extends StatelessWidget {
  const _QuickStats({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loc = MaterialLocalizations.of(context);
    final today = DateTime(now.year, now.month, now.day);
    // Semaine en cours, à partir du premier jour de la semaine local.
    final first = loc.firstDayOfWeekIndex; // 0 = dimanche
    final offset = (today.weekday % 7 - first + 7) % 7;
    final start = today.subtract(Duration(days: offset));
    final streak = wirdStore.streak;
    final m = currentMoment(now);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _MiniStat(
              icon: streak > 0
                  ? Icons.local_fire_department
                  : Icons.local_fire_department_outlined,
              color: SectionColors.streak,
              value: '$streak',
              label: l10n.streakLabel,
              onTap: () => openWird(context),
              footer: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 7; i++)
                    _DayDot(
                      done: wirdStore.readOn(start.add(Duration(days: i))),
                      today: start.add(Duration(days: i)) == today,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MiniStat(
              icon: Icons.format_list_numbered,
              color: SectionColors.wird,
              value: '${wirdStore.totals(StatsPeriod.today).verses}',
              label: l10n.statVerses,
              onTap: () => openWird(context),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FutureBuilder(
              future: AdhkarData.load(),
              builder: (context, snapshot) {
                final items = snapshot.data?.forMoment(m) ?? const <Dhikr>[];
                final done = adhkarStore.done(adhkarStore.today, m);
                final n = done ? items.length : adhkarStore.doneCount(m, items);
                return _MiniStat(
                  icon: m == AdhkarMoment.morning
                      ? Icons.wb_sunny_outlined
                      : Icons.nights_stay_outlined,
                  color: SectionColors.adhkar,
                  value: items.isEmpty ? '–' : '$n/${items.length}',
                  label: momentTitle(l10n, m),
                  done: done,
                  onTap: () => openAdhkarSession(context, m),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Petite vignette : icône, grand chiffre, libellé court.
class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.onTap,
    this.footer,
    this.done = false,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback onTap;
  final Widget? footer;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const Spacer(),
                  if (done) Icon(Icons.check_circle, color: color, size: 16),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.15,
                ),
              ),
              if (footer != null) ...[
                const Spacer(),
                const SizedBox(height: 6),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Titre de section précédé d'un petit trait de couleur.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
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
          childAspectRatio: 2.5,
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

/// Petit point d'un jour de la semaine : plein si lu, cerclé d'or pour
/// aujourd'hui.
class _DayDot extends StatelessWidget {
  const _DayDot({required this.done, required this.today});

  final bool done;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? SectionColors.streak : theme.colorScheme.outline,
        border: today
            ? Border.all(color: ImtidadColors.gold, width: 1.5)
            : null,
      ),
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
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 0.86,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final (icon, label, sub, onTap, color) in items)
          Card(
            margin: EdgeInsets.zero,
            child: Tooltip(
              message: sub,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TintedIcon(icon, color, size: 38),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.15,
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
