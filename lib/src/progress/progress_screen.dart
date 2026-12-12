import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../app/hijri_date.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../hifz/hifz_store.dart';
import '../hifz/hifz_tab.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/text_tools.dart';
import '../adhkar/adhkar_store.dart';
import '../challenges/dhikr_challenges.dart';
import '../siyam/siyam_store.dart';
import '../tabs/home_tab.dart' show StatTile, formatDuration;
import '../wird/wird_store.dart';
import 'progress.dart';

/// « Mon avancement » (تقدّمي) : tout le parcours depuis le début, avec un
/// filtre de période.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  ProgressPeriod _period = ProgressPeriod.all;

  late final Future<Map<Riwaya, QuranText>> _texts = _loadTexts();

  static Future<Map<Riwaya, QuranText>> _loadTexts() async => {
    for (final r in Riwaya.values) r: await quranRepository.load(r),
  };

  String _periodLabel(AppLocalizations l10n, ProgressPeriod p) => switch (p) {
    ProgressPeriod.all => l10n.progressAll,
    ProgressPeriod.years3 => l10n.progressYears(3),
    ProgressPeriod.years2 => l10n.progressYears(2),
    ProgressPeriod.year1 => l10n.progressYears(1),
    ProgressPeriod.months3 => l10n.progressMonths(3),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myProgress)),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          wirdStore,
          hifzStore,
          siyamStore,
          adhkarStore,
          dhikrChallengeStore,
          appSettings,
        ]),
        builder: (context, _) => FutureBuilder(
          future: _texts,
          builder: (context, snapshot) {
            final texts = snapshot.data;
            if (texts == null) return const SizedBox.shrink();
            final riwaya = appSettings.riwaya;
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final start = firstDay(
              appSettings.startDate,
              wirdStore,
              hifzStore,
              siyamStore,
            );
            final from = periodStart(_period, today, start);
            final (years, months) = seniority(start, today);
            final wird = wirdReport(wirdStore, from, today);
            final hifz = hifzReport(
              hifzStore,
              riwaya,
              texts[riwaya]!.allVerses.length,
              from,
              today,
            );
            final siyam = siyamReport(siyamStore, from, today);
            final adhkar = adhkarReport(adhkarStore, from, today);
            final ch = challengesReport(
              wird: wirdStore,
              hifz: hifzStore,
              siyam: siyamStore,
              texts: texts,
              hijriAdjust: appSettings.hijriAdjust,
              from: from,
              to: today,
              dhikr: dhikrChallengeStore,
            );
            Widget grid(List<Widget> tiles) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              children: tiles,
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final p in ProgressPeriod.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(_periodLabel(l10n, p)),
                            selected: _period == p,
                            onSelected: (_) => setState(() => _period = p),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.flag_circle_outlined,
                      color: ImtidadColors.gold,
                      size: 36,
                    ),
                    title: Text(
                      l10n.progressSince(
                        latinDigits(DateFormat.yMMMMd(lang).format(start)),
                      ),
                    ),
                    subtitle: Text(l10n.progressSeniority(years, months)),
                  ),
                ),
                const SizedBox(height: 8),
                _LevelCard(
                  RegularityLevel(
                    activeDays(
                      wirdStore,
                      hifzStore,
                      adhkarStore,
                      siyamStore,
                    ).length,
                  ),
                ),
                const SizedBox(height: 8),
                _Section(l10n.tabWird, SectionColors.wird),
                grid([
                  StatTile(
                    Icons.workspace_premium_outlined,
                    l10n.statKhatmas,
                    '${wird.khatmas}',
                    color: SectionColors.wird,
                  ),
                  StatTile(
                    Icons.format_list_numbered,
                    l10n.statVersesTotal,
                    compactCount(wird.verses, lang),
                    color: SectionColors.wird,
                  ),
                  StatTile(
                    Icons.event_available,
                    l10n.progressReadingDays,
                    '${wird.readingDays}',
                    color: SectionColors.wird,
                  ),
                  StatTile(
                    Icons.local_fire_department_outlined,
                    l10n.progressLongestStreak,
                    l10n.streakDays(wird.longestStreak),
                    color: SectionColors.wird,
                  ),
                  StatTile(
                    Icons.timer_outlined,
                    l10n.statTime,
                    formatDuration(l10n, Duration(seconds: wird.seconds)),
                    color: SectionColors.wird,
                  ),
                  StatTile(
                    Icons.star_outline,
                    l10n.statHasanatTotal,
                    compactCount(wird.hasanat, lang),
                    color: SectionColors.wird,
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Text(
                    l10n.hasanatNote,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 8),
                _Chart(
                  title: l10n.progressLast7,
                  bars: [
                    for (final (d, v, _) in lastDays(
                      wirdStore,
                      hifzStore,
                      today,
                    ))
                      (latinDigits(DateFormat.E(lang).format(d)), v),
                  ],
                  color: SectionColors.wird,
                ),
                _Chart(
                  title: l10n.progressMonthly,
                  bars: [
                    for (final (m, v) in monthlyVerses(wirdStore, from, today))
                      (latinDigits(DateFormat.MMM(lang).format(m)), v),
                  ],
                  color: SectionColors.coran,
                  line: true,
                ),
                const SizedBox(height: 8),
                _Section(l10n.tabHifz, SectionColors.hifz),
                grid([
                  StatTile(
                    Icons.psychology_outlined,
                    l10n.hifzMemorized,
                    '${hifz.memorized} / ${hifz.total}',
                    color: SectionColors.hifz,
                  ),
                  StatTile(
                    Icons.pie_chart_outline,
                    l10n.hifzRemaining(hifz.total - hifz.memorized),
                    '${(hifz.memorized * 100 / hifz.total).toStringAsFixed(1)} %',
                    color: SectionColors.hifz,
                  ),
                  StatTile(
                    Icons.speed,
                    l10n.progressPace,
                    hifz.monthlyPace.toStringAsFixed(1),
                    color: SectionColors.hifz,
                  ),
                  StatTile(
                    Icons.quiz_outlined,
                    l10n.progressQuiz,
                    hifz.quiz == 0
                        ? '—'
                        : '${(hifz.quizOk * 100 / hifz.quiz).round()} %',
                    color: SectionColors.hifz,
                  ),
                  StatTile(
                    Icons.mic_none,
                    l10n.tasmi3Title,
                    '${hifz.tasmi3}',
                    color: SectionColors.hifz,
                  ),
                  StatTile(
                    Icons.error_outline,
                    l10n.progressTasmi3Errors,
                    hifz.tasmi3ErrorRate == null
                        ? '—'
                        : '${hifz.tasmi3ErrorRate!.toStringAsFixed(1)} %',
                    color: SectionColors.hifz,
                  ),
                ]),
                const SizedBox(height: 8),
                HifzJuzGrid(riwaya: riwaya, text: texts[riwaya]!),
                _Section(l10n.tabAdhkar, SectionColors.adhkar),
                grid([
                  StatTile(
                    Icons.wb_sunny_outlined,
                    l10n.adhkarMorning,
                    l10n.streakDays(adhkar.morning),
                    color: SectionColors.adhkar,
                  ),
                  StatTile(
                    Icons.nights_stay_outlined,
                    l10n.adhkarEvening,
                    l10n.streakDays(adhkar.evening),
                    color: SectionColors.adhkar,
                  ),
                  StatTile(
                    Icons.wb_twilight,
                    l10n.progressAdhkarBoth,
                    l10n.streakDays(adhkar.both),
                    color: SectionColors.adhkar,
                  ),
                  StatTile(
                    Icons.touch_app_outlined,
                    l10n.tasbihTotal,
                    '${adhkarStore.tasbihTotal}',
                    color: SectionColors.adhkar,
                  ),
                ]),
                const SizedBox(height: 8),
                _Section(l10n.tabSiyam, SectionColors.siyam),
                grid([
                  StatTile(
                    Icons.event_available,
                    l10n.progressFasts,
                    '${siyam.fasts}',
                    color: SectionColors.siyam,
                  ),
                  StatTile(
                    Icons.calendar_view_week,
                    l10n.progressMondayThursday,
                    '${siyam.mondayThursday}',
                    color: SectionColors.siyam,
                  ),
                  StatTile(
                    Icons.brightness_3_outlined,
                    l10n.fastBid,
                    '${siyam.whiteDays}',
                    color: SectionColors.siyam,
                  ),
                  StatTile(
                    Icons.replay,
                    l10n.progressQada,
                    '${siyam.qadaRemaining}',
                    color: SectionColors.siyam,
                  ),
                ]),
                const SizedBox(height: 8),
                _Section(l10n.challengesTitle, SectionColors.challenges),
                grid([
                  StatTile(
                    Icons.emoji_events_outlined,
                    l10n.progressChallengesDone,
                    '${ch.total}',
                  ),
                  StatTile(
                    Icons.auto_awesome,
                    l10n.progressKahfFridays,
                    '${ch.kahfFridays}',
                  ),
                  StatTile(
                    Icons.menu_book_outlined,
                    l10n.progressKursiDays,
                    '${ch.kursiDays}',
                  ),
                  StatTile(
                    Icons.favorite_outline,
                    l10n.progressSalawatFridays,
                    '${ch.salawatFridays}',
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.color);

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(color: color, fontWeight: FontWeight.bold),
    ),
  );
}

/// Petit graphique : barres (ou courbe) avec une étiquette sous chaque
/// valeur.
class _Chart extends StatelessWidget {
  const _Chart({
    required this.title,
    required this.bars,
    required this.color,
    this.line = false,
  });

  final String title;
  final List<(String, int)> bars;
  final Color color;
  final bool line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final max = bars.fold(0, (m, b) => math.max(m, b.$2));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: line
                  ? CustomPaint(
                      size: Size.infinite,
                      painter: _LinePainter(
                        [for (final b in bars) b.$2],
                        color,
                        theme.colorScheme.outlineVariant,
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (_, v) in bars)
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  v == 0 ? '' : compactCount(v, lang),
                                  style: theme.textTheme.labelSmall,
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  height: max == 0 ? 2 : 2 + 100 * v / max,
                                  decoration: BoxDecoration(
                                    color: v == 0
                                        ? theme.colorScheme.outlineVariant
                                        : color,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final (label, _) in bars)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: bars.length > 8 ? 9 : null,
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

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color, this.grid);

  final List<int> values;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 0; k <= 2; k++) {
      final y = size.height * k / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    if (values.isEmpty) return;
    final max = values.fold(0, math.max);
    final step = size.width / values.length;
    Offset at(int i) => Offset(
      step * (i + 0.5),
      size.height - 6 - (max == 0 ? 0 : (size.height - 12) * values[i] / max),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), 4, dot);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values;
}

/// Niveau de régularité : jours actifs depuis le début, et ce qu'il reste
/// pour le niveau suivant.
class _LevelCard extends StatelessWidget {
  const _LevelCard(this.level);

  final RegularityLevel level;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final next = level.nextAt;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  level.isMax ? Icons.park_outlined : Icons.eco_outlined,
                  color: ImtidadColors.gold,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.levelTitle(
                          level.level,
                          l10n.levelName('${level.level}'),
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(l10n.levelActiveDays(level.days)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: level.ratio,
                minHeight: 10,
                color: ImtidadColors.gold,
                backgroundColor: ImtidadColors.gold.withValues(alpha: 0.18),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              next == null
                  ? l10n.levelMax
                  : l10n.levelNext(
                      next - level.days,
                      l10n.levelName('${level.level + 1}'),
                    ),
            ),
            const SizedBox(height: 4),
            Text(l10n.levelNote, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
