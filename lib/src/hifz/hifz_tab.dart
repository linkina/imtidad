import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../app/hijri_date.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../app/compact_ui.dart';
import 'hifz_quiz_screen.dart';
import 'hifz_session_screen.dart';
import 'hifz_setup_screen.dart';
import 'hifz_store.dart';
import 'known_picker.dart';
import 'learn_screen.dart';
import 'mistake_sheet.dart';
import '../audio/tasmi3_screen.dart';
import '../reader/go_to_sheet.dart';

/// Ouvre une séance de hifz.
Future<void> openHifzSession(
  BuildContext context,
  QuranText text,
  List<int> indexes,
  HifzSessionKind kind,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => kind == HifzSessionKind.learn
        ? LearnScreen(riwaya: appSettings.riwaya, text: text, indexes: indexes)
        : HifzSessionScreen(
            riwaya: appSettings.riwaya,
            text: text,
            indexes: indexes,
            kind: kind,
          ),
  ),
);

/// Ouvre Apprendre ou Tasmi3 après le choix des versets : la portion ou
/// la révision du jour, ou d'autres versets.
Future<void> openHifzMode(
  BuildContext context,
  Riwaya riwaya,
  QuranText text, {
  required bool tasmi3,
}) async {
  final l10n = AppLocalizations.of(context);
  final plan = hifzStore.isSetUp(riwaya) ? hifzStore.plan(riwaya, text) : null;
  final last = tasmi3 ? hifzStore.lastRecitations(riwaya).lastOrNull : null;
  final next = tasmi3 ? hifzStore.continuation(riwaya, text) : null;
  final suggestions = <(String, List<int>)>[
    if (next != null) (l10n.hifzContinue, next),
    if (last != null)
      (l10n.hifzRedoLast, [for (var i = last.first; i <= last.last; i++) i]),
    if (!tasmi3 && plan != null && plan.sabaq.isNotEmpty)
      (l10n.hifzSabaq, plan.sabaq),
    if (tasmi3 && plan != null)
      for (final p in [...plan.sabqi, ...plan.manzil].take(4))
        (l10n.hifzTodayReview, p),
  ];
  final choice = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  tasmi3
                      ? l10n.hifzChooseTitleTasmi3
                      : l10n.hifzChooseTitleLearn,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              // Le choix libre passe en premier : il reste visible quel que
              // soit le nombre de révisions du jour.
              ListTile(
                leading: const Icon(Icons.edit_note, color: SectionColors.hifz),
                title: Text(l10n.hifzChooseOther),
                subtitle: Text(
                  riwaya == Riwaya.warsh
                      ? l10n.hifzChooseHintThumn
                      : l10n.hifzChooseHintQuarter,
                ),
                onTap: () async {
                  final divisions = await QuranDivisions.load(riwaya, text);
                  if (!context.mounted) return;
                  final r = await showPassageSheet(
                    context,
                    riwaya: riwaya,
                    text: text,
                    divisions: divisions,
                  );
                  if (r != null && context.mounted) {
                    Navigator.pop(context, [
                      for (var i = r.$1; i <= r.$2; i++) i,
                    ]);
                  }
                },
              ),
              if (suggestions.isNotEmpty) const Divider(height: 1),
              for (final (label, p) in suggestions)
                ListTile(
                  leading: Icon(
                    label == l10n.hifzContinue
                        ? Icons.play_arrow
                        : label == l10n.hifzRedoLast
                        ? Icons.replay
                        : Icons.today_outlined,
                    color: SectionColors.hifz,
                  ),
                  title: Text(label),
                  subtitle: Text(passageLabel(l10n, text, [p.first, p.last])),
                  onTap: () => Navigator.pop(context, p),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
  if (choice == null || choice.isEmpty || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => tasmi3
          ? Tasmi3Screen(riwaya: riwaya, text: text, indexes: choice)
          : LearnScreen(riwaya: riwaya, text: text, indexes: choice),
    ),
  );
}

/// Raccourcis du hifz : Apprendre et Tasmi3, puis le quiz et le journal
/// des erreurs une fois le hifz configuré.
class HifzModes extends StatelessWidget {
  const HifzModes({
    super.key,
    required this.riwaya,
    required this.text,
    this.withQuiz = false,
  });

  final Riwaya riwaya;
  final QuranText text;
  final bool withQuiz;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void push(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    final errors = withQuiz ? hifzStore.errors(riwaya).length : 0;
    final items = <Shortcut>[
      (
        icon: Icons.headphones,
        label: l10n.hifzLearn,
        sub: l10n.hifzLearnCardSub,
        color: SectionColors.hifz,
        onTap: () => openHifzMode(context, riwaya, text, tasmi3: false),
      ),
      (
        icon: Icons.mic_none,
        label: l10n.hifzTasmi3Tile,
        sub: l10n.hifzTasmi3CardSub,
        color: SectionColors.adhkar,
        onTap: () => openHifzMode(context, riwaya, text, tasmi3: true),
      ),
      if (withQuiz) ...[
        (
          icon: Icons.quiz_outlined,
          label: hifzStore.quizDoneToday(riwaya)
              ? l10n.hifzQuizNew
              : l10n.hifzQuiz,
          sub: l10n.hifzQuizSub,
          color: SectionColors.coran,
          onTap: () => push(HifzQuizScreen(riwaya: riwaya, text: text)),
        ),
        (
          icon: Icons.error_outline,
          label: l10n.hifzErrors,
          sub: errors > 0 ? l10n.hifzErrorsCount(errors) : l10n.hifzNoErrors,
          color: errors > 0 ? SectionColors.siyam : SectionColors.qibla,
          onTap: () => push(HifzErrorsScreen(riwaya: riwaya, text: text)),
        ),
      ],
    ];
    return withQuiz ? ShortcutGrid(items: items) : ShortcutPairs(items: items);
  }
}

/// Onglet Hifz : plan du jour, quiz, journal des erreurs, avancement,
/// calendrier, rythme et rappel.
class HifzTab extends StatefulWidget {
  const HifzTab({super.key});

  @override
  State<HifzTab> createState() => _HifzTabState();
}

class _HifzTabState extends State<HifzTab> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([hifzStore, appSettings]),
      builder: (context, _) {
        final riwaya = appSettings.riwaya;
        return FutureBuilder(
          future: quranRepository.load(riwaya),
          builder: (context, snapshot) {
            final text = snapshot.data;
            // Pas d'indicateur animé : le texte se charge en un instant.
            if (text == null) return const SizedBox.shrink();
            final title = Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                l10n.tabHifz,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: SectionColors.hifz,
                ),
              ),
            );
            if (!hifzStore.isSetUp(riwaya)) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  title,
                  _SetupCard(riwaya: riwaya, text: text),
                  const SizedBox(height: 16),
                  SectionTitle(l10n.quickAccess, color: SectionColors.hifz),
                  const SizedBox(height: 8),
                  HifzModes(riwaya: riwaya, text: text),
                  const SizedBox(height: 16),
                  SectionTitle(l10n.challengesHifz, color: SectionColors.hifz),
                  const SizedBox(height: 8),
                  const ChallengesLink(tab: ChallengeTab.hifz),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                title,
                HifzPlanCard(riwaya: riwaya, text: text),
                const SizedBox(height: 10),
                _Stats(riwaya: riwaya, text: text),
                const SizedBox(height: 16),
                SectionTitle(l10n.quickAccess, color: SectionColors.hifz),
                const SizedBox(height: 8),
                HifzModes(riwaya: riwaya, text: text, withQuiz: true),
                const SizedBox(height: 8),
                CompactBanner(
                  icon: Icons.bookmark_added_outlined,
                  color: SectionColors.hifz,
                  title: l10n.hifzKnownButton,
                  subtitle: l10n.knownCount(hifzStore.memorizedCount(riwaya)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          KnownPickerScreen(riwaya: riwaya, text: text),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle(l10n.myStats, color: SectionColors.hifz),
                const SizedBox(height: 4),
                HifzJuzGrid(riwaya: riwaya, text: text),
                _HifzCalendar(
                  month: _month,
                  onMonth: (m) => setState(() => _month = m),
                ),
                const SizedBox(height: 8),
                _ManualCard(riwaya: riwaya, text: text),
                const SizedBox(height: 8),
                const _RhythmCard(),
                const SizedBox(height: 16),
                SectionTitle(l10n.challengesHifz, color: SectionColors.hifz),
                const SizedBox(height: 8),
                const ChallengesLink(tab: ChallengeTab.hifz),
              ],
            );
          },
        );
      },
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HeroCard(
      colors: heroColors(SectionColors.hifz),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: HeroTexts(
                  title: l10n.hifzSetupTitle,
                  lines: [
                    const SizedBox(height: 4),
                    HeroLine(l10n.hifzSetupIntro),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.psychology_outlined,
                color: Colors.white70,
                size: 48,
              ),
            ],
          ),
          const SizedBox(height: 12),
          HeroButton(
            icon: Icons.play_arrow,
            label: l10n.hifzSetupStart,
            color: SectionColors.hifz,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HifzSetupScreen(riwaya: riwaya, text: text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Plan du jour (ou de demain, une fois celui du jour terminé).
class HifzPlanCard extends StatelessWidget {
  const HifzPlanCard({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = hifzStore.plan(riwaya, text);
    final done = today.isEmpty;
    final tomorrow = done
        ? hifzStore.plan(
            riwaya,
            text,
            on: hifzStore.today.add(const Duration(days: 1)),
          )
        : null;
    final shown = tomorrow ?? today;
    Widget part(
      IconData icon,
      String label,
      List<List<int>> passages,
      HifzSessionKind kind,
      String empty,
    ) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeroLine(label, bold: true),
                if (passages.isEmpty)
                  HeroLine(empty)
                else
                  for (final p in passages.take(3))
                    HeroLine(passageLabel(l10n, text, p)),
                if (passages.length > 3) const HeroLine('…'),
              ],
            ),
          ),
          if (!done && passages.isNotEmpty)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: SectionColors.hifz,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () => openHifzSession(context, text, [
                for (final x in passages) ...x,
              ], kind),
              child: Text(
                kind == HifzSessionKind.learn
                    ? l10n.hifzLearn
                    : l10n.hifzReview,
              ),
            ),
        ],
      ),
    );
    return HeroCard(
      colors: heroColors(SectionColors.hifz),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (done) ...[
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: HeroTexts(
                  title: done ? l10n.hifzPlanDone : l10n.hifzTodayPlan,
                  lines: [if (done) HeroLine(l10n.hifzTomorrow)],
                ),
              ),
            ],
          ),
          part(
            Icons.add_circle_outline,
            l10n.hifzSabaq,
            [if (shown.sabaq.isNotEmpty) shown.sabaq],
            HifzSessionKind.learn,
            l10n.hifzNothingNew,
          ),
          part(
            Icons.history,
            l10n.hifzSabqi,
            shown.sabqi,
            HifzSessionKind.review,
            l10n.hifzNoReview,
          ),
          part(
            Icons.auto_stories_outlined,
            l10n.hifzManzil,
            shown.manzil,
            HifzSessionKind.review,
            l10n.hifzNoReview,
          ),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final n = hifzStore.memorizedCount(riwaya);
    final total = text.allVerses.length;
    final now = hifzStore.today;
    return MiniStatRow(
      children: [
        MiniStat(
          icon: Icons.psychology_outlined,
          color: SectionColors.hifz,
          value: '$n',
          label: l10n.hifzMemorized,
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MiniNote('${(n * 100 / total).toStringAsFixed(1)} %'),
              const SizedBox(height: 3),
              MiniBar(value: n / total, color: SectionColors.hifz),
            ],
          ),
        ),
        MiniStat(
          icon: Icons.calendar_month_outlined,
          color: SectionColors.coran,
          value: '${hifzStore.learnedInMonth(now.year, now.month)}',
          label: l10n.hifzThisMonth,
          footer: MiniNote(l10n.hifzRemaining(total - n)),
        ),
        MiniStat(
          icon: hifzStore.streak > 0
              ? Icons.local_fire_department
              : Icons.local_fire_department_outlined,
          color: SectionColors.streak,
          value: '${hifzStore.streak}',
          label: l10n.streakLabel,
        ),
      ],
    );
  }
}

/// Grille des 30 juz' (Hafs : limites officielles ; Warsh : pas encore).
class HifzJuzGrid extends StatelessWidget {
  const HifzJuzGrid({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return FutureBuilder(
      future: QuranDivisions.load(riwaya, text),
      builder: (context, snapshot) {
        final div = snapshot.data;
        if (div == null) return const SizedBox.shrink();
        final cards = hifzStore.cards(riwaya);
        final counts = List.filled(30, 0);
        for (final i in cards.keys) {
          counts[div.juzOf(i) - 1]++;
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.hifzJuzGrid, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 10,
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                    children: [
                      for (var j = 0; j < 30; j++)
                        () {
                          final start = div.juzStarts[j];
                          final end = j == 29
                              ? text.allVerses.length
                              : div.juzStarts[j + 1];
                          final ratio = counts[j] / (end - start);
                          return Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: SectionColors.hifz.withValues(
                                alpha: 0.08 + 0.9 * ratio,
                              ),
                            ),
                            child: Text(
                              '${j + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: ratio > 0.5 ? Colors.white : null,
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HifzCalendar extends StatelessWidget {
  const _HifzCalendar({required this.month, required this.onMonth});

  final DateTime month;
  final ValueChanged<DateTime> onMonth;

  static Color? colorOf(HifzActivity a) => switch (a) {
    HifzActivity.learned => SectionColors.hifz,
    HifzActivity.reviewed => StyleColors.accentDark,
    HifzActivity.both => SectionColors.adhkar,
    HifzActivity.none => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final material = MaterialLocalizations.of(context);
    final firstDow = material.firstDayOfWeekIndex;
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final offset = (first.weekday % 7 - firstDow) % 7;
    final today = hifzStore.today;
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
                        l10n.hifzCalendar,
                        style: theme.textTheme.labelMedium,
                      ),
                      Text(
                        latinDigits(DateFormat.yMMMM(lang).format(month)),
                        style: theme.textTheme.titleMedium,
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
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.15,
              children: [
                for (var i = 0; i < offset; i++) const SizedBox(),
                for (var d = 1; d <= daysInMonth; d++)
                  () {
                    final day = DateTime(month.year, month.month, d);
                    final c = colorOf(hifzStore.activityOn(day));
                    return Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(10),
                        border: day == today
                            ? Border.all(color: ImtidadColors.gold, width: 2)
                            : null,
                      ),
                      child: Text(
                        '$d',
                        style: TextStyle(
                          color: c != null ? Colors.white : null,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }(),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final (a, label) in [
                  (HifzActivity.learned, l10n.hifzLegendNew),
                  (HifzActivity.reviewed, l10n.hifzLegendReview),
                  (HifzActivity.both, l10n.hifzLegendBoth),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: colorOf(a),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(label, style: theme.textTheme.labelSmall),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualCard extends StatelessWidget {
  const _ManualCard({required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  Future<void> _manual(BuildContext context, bool learned) async {
    final l10n = AppLocalizations.of(context);
    final p = await showPassageDialog(
      context,
      riwaya,
      text,
      title: learned ? l10n.hifzManualLearned : l10n.hifzManualReviewed,
    );
    if (p == null) return;
    final indexes = [for (var i = p.$1; i <= p.$2; i++) i];
    if (learned) {
      await hifzStore.markLearned(riwaya, indexes);
    } else {
      await hifzStore.grade(riwaya, text, indexes, HifzGrade.good);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.hifzManual, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l10n.hifzManualLearned),
                    onPressed: () => _manual(context, true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.history),
                    label: Text(l10n.hifzManualReviewed),
                    onPressed: () => _manual(context, false),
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

class _RhythmCard extends StatelessWidget {
  const _RhythmCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final m = hifzStore.reminderMinutes;
    final time = TimeOfDay(hour: m ~/ 60, minute: m % 60);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.hifzSettings, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(l10n.hifzNewPerDay(hifzStore.newPerDay)),
            Slider(
              value: hifzStore.newPerDay.toDouble().clamp(1, 20),
              min: 1,
              max: 20,
              divisions: 19,
              activeColor: SectionColors.hifz,
              label: '${hifzStore.newPerDay}',
              onChanged: (v) => hifzStore.setRhythm(newPerDay: v.round()),
            ),
            Text(l10n.hifzReviewPages(hifzStore.reviewPages)),
            Slider(
              value: hifzStore.reviewPages.toDouble().clamp(1, 20),
              min: 1,
              max: 20,
              divisions: 19,
              activeColor: SectionColors.hifz,
              label: '${hifzStore.reviewPages}',
              onChanged: (v) => hifzStore.setRhythm(reviewPages: v.round()),
            ),
            SegmentedButton<HifzOrder>(
              segments: [
                ButtonSegment(
                  value: HifzOrder.backward,
                  label: Text(l10n.hifzOrderBackward),
                ),
                ButtonSegment(
                  value: HifzOrder.forward,
                  label: Text(l10n.hifzOrderForward),
                ),
              ],
              selected: {hifzStore.order},
              onSelectionChanged: (s) => hifzStore.setRhythm(order: s.first),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: hifzStore.reminder,
              activeThumbColor: SectionColors.hifz,
              title: Text(l10n.hifzReminder),
              subtitle: Text(l10n.hifzReminderAt(time.format(context))),
              onChanged: (v) => hifzStore.setReminder(on: v),
            ),
            if (hifzStore.reminder)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: const Icon(Icons.schedule),
                  label: Text(l10n.hifzReminderChange),
                  onPressed: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (t != null) {
                      await hifzStore.setReminder(
                        minutes: t.hour * 60 + t.minute,
                      );
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Journal des erreurs : chaque verset revient jusqu'à être bien su.
class HifzErrorsScreen extends StatelessWidget {
  const HifzErrorsScreen({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.hifzErrors)),
      body: ListenableBuilder(
        listenable: hifzStore,
        builder: (context, _) {
          final errors = hifzStore.errors(riwaya);
          if (errors.isEmpty) {
            return Center(child: Text(l10n.hifzNoErrors));
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final e in errors)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.verseRef(
                            suraName(text.allVerses[e.index].sura),
                            text.allVerses[e.index].sura,
                            text.allVerses[e.index].number,
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          l10n.hifzErrorTimes(e.count),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${text.allVerses[e.index].text}'
                          '${text.allVerses[e.index].endMarker}',
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: riwaya.fontFamily,
                            fontSize: 22 * appSettings.quranScale,
                            height: 1.9,
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: SectionColors.hifz,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => showMistakeSheet(
                              context,
                              riwaya,
                              text,
                              e.index,
                            ),
                            child: Text(l10n.hifzReview),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
