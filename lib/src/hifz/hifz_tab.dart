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
import '../tabs/home_tab.dart' show StatTile, TintedIcon;
import 'hifz_quiz_screen.dart';
import 'hifz_session_screen.dart';
import 'hifz_setup_screen.dart';
import 'hifz_store.dart';
import 'known_picker.dart';
import 'learn_screen.dart';
import '../audio/tasmi3_screen.dart';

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
  final suggestions = <(String, List<int>)>[
    if (!tasmi3 && plan != null && plan.sabaq.isNotEmpty)
      (l10n.hifzSabaq, plan.sabaq),
    if (tasmi3 && plan != null)
      for (final p in [...plan.sabqi, ...plan.manzil].take(4))
        (l10n.hifzTodayReview, p),
  ];
  final choice = await showModalBottomSheet<List<int>>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.hifzChooseTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            for (final (label, p) in suggestions)
              ListTile(
                leading: const Icon(
                  Icons.today_outlined,
                  color: SectionColors.hifz,
                ),
                title: Text(label),
                subtitle: Text(passageLabel(l10n, text, [p.first, p.last])),
                onTap: () => Navigator.pop(context, p),
              ),
            ListTile(
              leading: const Icon(Icons.edit_note, color: SectionColors.hifz),
              title: Text(l10n.hifzChooseOther),
              onTap: () async {
                final r = await showPassageDialog(
                  context,
                  riwaya,
                  text,
                  title: l10n.hifzChooseOther,
                );
                if (r != null && context.mounted) {
                  Navigator.pop(context, [
                    for (var i = r.$1; i <= r.$2; i++) i,
                  ]);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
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

/// Deux grandes cartes : Apprendre et Tasmi3.
class HifzModes extends StatelessWidget {
  const HifzModes({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget card(IconData icon, String title, String sub, bool tasmi3) =>
        Expanded(
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openHifzMode(context, riwaya, text, tasmi3: tasmi3),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TintedIcon(icon, SectionColors.hifz, size: 44),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(sub, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(Icons.headphones, l10n.hifzLearn, l10n.hifzLearnCardSub, false),
          const SizedBox(width: 4),
          card(
            Icons.mic_none,
            l10n.hifzTasmi3Card,
            l10n.hifzTasmi3CardSub,
            true,
          ),
        ],
      ),
    );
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
                  HifzModes(riwaya: riwaya, text: text),
                  const SizedBox(height: 8),
                  _SetupCard(riwaya: riwaya, text: text),
                  const SizedBox(height: 16),
                  const ChallengesLink(tab: ChallengeTab.hifz),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                title,
                HifzModes(riwaya: riwaya, text: text),
                const SizedBox(height: 4),
                Card(
                  child: ListTile(
                    leading: const TintedIcon(
                      Icons.bookmark_added_outlined,
                      SectionColors.hifz,
                      size: 40,
                    ),
                    title: Text(l10n.hifzKnownButton),
                    subtitle: Text(
                      l10n.knownCount(hifzStore.memorizedCount(riwaya)),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            KnownPickerScreen(riwaya: riwaya, text: text),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                HifzPlanCard(riwaya: riwaya, text: text),
                const SizedBox(height: 8),
                _QuizAndErrors(riwaya: riwaya, text: text),
                const SizedBox(height: 8),
                _Stats(riwaya: riwaya, text: text),
                const SizedBox(height: 8),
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
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const TintedIcon(
              Icons.psychology_outlined,
              SectionColors.hifz,
              size: 64,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.hifzSetupTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.hifzSetupIntro, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: SectionColors.hifz,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
              ),
              icon: const Icon(Icons.play_arrow),
              label: Text(l10n.hifzSetupStart),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HifzSetupScreen(riwaya: riwaya, text: text),
                ),
              ),
            ),
          ],
        ),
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
    final theme = Theme.of(context);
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
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintedIcon(icon, SectionColors.hifz, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                if (passages.isEmpty)
                  Text(empty, style: theme.textTheme.bodySmall)
                else
                  for (final p in passages.take(3))
                    Text(
                      passageLabel(l10n, text, p),
                      style: theme.textTheme.bodySmall,
                    ),
                if (passages.length > 3)
                  Text('…', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (!done && passages.isNotEmpty)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SectionColors.hifz,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (done) ...[
              Row(
                children: [
                  const Icon(Icons.check_circle, color: StyleColors.accentDark),
                  const SizedBox(width: 8),
                  Text(
                    l10n.hifzPlanDone,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(l10n.hifzTomorrow, style: theme.textTheme.labelLarge),
            ] else
              Text(
                l10n.hifzTodayPlan,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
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
      ),
    );
  }
}

class _QuizAndErrors extends StatelessWidget {
  const _QuizAndErrors({required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final errors = hifzStore.errors(riwaya).length;
    return Column(
      children: [
        Card(
          child: ListTile(
            leading: const TintedIcon(
              Icons.quiz_outlined,
              SectionColors.hifz,
              size: 40,
            ),
            title: Text(l10n.hifzQuiz),
            subtitle: Text(l10n.hifzQuizSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HifzQuizScreen(riwaya: riwaya, text: text),
              ),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: TintedIcon(
              Icons.error_outline,
              errors > 0 ? SectionColors.siyam : SectionColors.hifz,
              size: 40,
            ),
            title: Text(l10n.hifzErrors),
            subtitle: Text(
              errors > 0 ? l10n.hifzErrorsCount(errors) : l10n.hifzNoErrors,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HifzErrorsScreen(riwaya: riwaya, text: text),
              ),
            ),
          ),
        ),
      ],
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
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.7,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      children: [
        StatTile(
          Icons.psychology_outlined,
          l10n.hifzMemorized,
          '$n / $total',
          color: SectionColors.hifz,
        ),
        StatTile(
          Icons.pie_chart_outline,
          l10n.hifzRemaining(total - n),
          '${(n * 100 / total).toStringAsFixed(1)} %',
          color: SectionColors.hifz,
        ),
        StatTile(
          Icons.calendar_month_outlined,
          l10n.hifzThisMonth,
          '${hifzStore.learnedInMonth(now.year, now.month)}',
          color: SectionColors.hifz,
        ),
        StatTile(
          Icons.local_fire_department_outlined,
          l10n.streakLabel,
          l10n.streakDays(hifzStore.streak),
          color: SectionColors.hifz,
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
                    crossAxisCount: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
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
                              borderRadius: BorderRadius.circular(8),
                              color: SectionColors.hifz.withValues(
                                alpha: 0.08 + 0.9 * ratio,
                              ),
                            ),
                            child: Text(
                              '${j + 1}',
                              style: TextStyle(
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
                            onPressed: () => openHifzSession(context, text, [
                              e.index,
                            ], HifzSessionKind.review),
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
