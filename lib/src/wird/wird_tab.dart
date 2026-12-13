import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';
import '../app/compact_ui.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/divisions.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../quran/text_tools.dart';
import '../reader/go_to_sheet.dart';
import '../reader/bookmarks_screen.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/verse_reader_screen.dart';
import '../tabs/home_tab.dart';
import 'manual_entry_screen.dart';
import 'wird_store.dart';

/// Onglet Wird : objectif du jour, reprise, lecture libre, saisie manuelle,
/// hasanat (motivation seulement), puis les défis du wird.
class WirdTab extends StatelessWidget {
  const WirdTab({super.key});

  void _open(BuildContext context, ReaderMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MushafReaderScreen(riwaya: appSettings.riwaya, mode: mode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([wirdStore, appSettings]),
      builder: (context, _) {
        final riwaya = appSettings.riwaya;
        final pos = wirdStore.position(riwaya);
        final khatma = pos / riwaya.expectedVerses;
        final lang = Localizations.localeOf(context).languageCode;
        final hasanatToday = compactCount(wirdStore.today.hasanat, lang);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.tabWird,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: SectionColors.wird,
                    ),
                  ),
                ),
                const StreakBadge(),
              ],
            ),
            const SizedBox(height: 12),
            _WirdHero(
              riwaya: riwaya,
              khatma: khatma,
              onEditGoal: () => _editGoal(context),
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.menu_book),
                  label: Text(l10n.displayPage),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.view_carousel_outlined),
                  label: Text(l10n.displayVerse),
                ),
              ],
              selected: {wirdStore.versePerVerse},
              onSelectionChanged: (s) => wirdStore.setVersePerVerse(s.first),
            ),
            const SizedBox(height: 10),
            const RamadanWirdCard(),
            MiniStatRow(
              children: [
                MiniStat(
                  icon: Icons.star_outline,
                  color: SectionColors.wird,
                  value: hasanatToday,
                  label: l10n.statHasanatToday,
                  footer: MiniNote(
                    '${l10n.statHasanatTotal} : '
                    '${compactCount(wirdStore.totalHasanat, lang)}',
                  ),
                ),
                MiniStat(
                  icon: Icons.workspace_premium_outlined,
                  color: SectionColors.bookmarks,
                  value: '${wirdStore.khatmas(riwaya)}',
                  label: l10n.statKhatmas,
                ),
                MiniStat(
                  icon: Icons.format_list_numbered,
                  color: SectionColors.coran,
                  value: '${wirdStore.totals(StatsPeriod.all).verses}',
                  label: l10n.statVersesTotal,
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
            const SizedBox(height: 16),
            SectionTitle(l10n.quickAccess, color: SectionColors.wird),
            const SizedBox(height: 8),
            ShortcutPairs(
              items: [
                (
                  icon: Icons.auto_stories,
                  label: l10n.readerModeFree,
                  sub: l10n.readerModeFree,
                  color: SectionColors.coran,
                  onTap: () => _open(context, ReaderMode.free),
                ),
                (
                  icon: Icons.edit_note,
                  label: l10n.wirdManual,
                  sub: l10n.wirdManual,
                  color: SectionColors.wird,
                  onTap: () => showManualEntry(context, riwaya),
                ),
                (
                  icon: Icons.flag_outlined,
                  label: l10n.wirdChangeStart,
                  sub: l10n.wirdChangeStart,
                  color: SectionColors.hifz,
                  onTap: () => chooseWirdStart(context, riwaya),
                ),
                (
                  icon: Icons.favorite_border,
                  label: l10n.likedVerses,
                  sub: l10n.likedVerses,
                  color: SectionColors.siyam,
                  onTap: () => openLikedVerses(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionTitle(l10n.remindersTitle, color: SectionColors.wird),
            const SizedBox(height: 8),
            const _WirdReminders(),
            const SizedBox(height: 16),
            SectionTitle(l10n.challengesWird, color: SectionColors.wird),
            const SizedBox(height: 8),
            const ChallengesLink(tab: ChallengeTab.wird),
          ],
        );
      },
    );
  }

  /// Durées proposées pour finir une khatma, en jours.
  static const _durations = [7, 10, 15, 30, 40, 60];

  /// Objectif du wird : une quantité par jour, ou finir une khatma en N
  /// jours ou à une date (l'objectif du jour se calcule alors en pages).
  Future<void> _editGoal(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var unit = wirdStore.unit;
    var amount = wirdStore.amount;
    var khatmaMode = wirdStore.planEnd != null;
    DateTime? end = wirdStore.planDone ? null : wirdStore.planEnd;
    int? days;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final options = goalOptions[unit]!;
          if (!options.contains(amount)) amount = options[1];
          final daily = <Widget>[
            RadioGroup<WirdUnit>(
              groupValue: unit,
              onChanged: (v) => setState(() => unit = v!),
              child: Column(
                children: [
                  for (final u in WirdUnit.values)
                    RadioListTile<WirdUnit>(
                      value: u,
                      title: Text(unitLabel(l10n, u)),
                    ),
                ],
              ),
            ),
            DropdownButton<double>(
              value: amount,
              items: [
                for (final a in options)
                  DropdownMenuItem(
                    value: a,
                    child: Text('${formatAmount(a)} ${unitLabel(l10n, unit)}'),
                  ),
              ],
              onChanged: (v) => setState(() => amount = v!),
            ),
            if (wirdStore.planEnd != null) ...[
              const SizedBox(height: 8),
              Text(
                l10n.khatmaPlanGoalNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ];
          final khatma = <Widget>[
            Text(l10n.khatmaPlanIntro),
            const SizedBox(height: 12),
            Text(
              l10n.khatmaPlanChoose,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final d in _durations)
                  ChoiceChip(
                    label: Text(l10n.khatmaPlanDays(d)),
                    selected: days == d,
                    onSelected: (_) => setState(() {
                      days = d;
                      // « En 30 jours » : aujourd'hui est le premier des 30.
                      end = DateTime(
                        today.year,
                        today.month,
                        today.day + d - 1,
                      );
                    }),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: Text(l10n.khatmaPlanPickDate),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: end ?? today.add(const Duration(days: 29)),
                      firstDate: today,
                      lastDate: today.add(const Duration(days: 3 * 366)),
                    );
                    if (picked != null) {
                      setState(() {
                        days = null;
                        end = picked;
                      });
                    }
                  },
                ),
              ],
            ),
            if (end case final e?) ...[
              const SizedBox(height: 12),
              Text(
                l10n.khatmaPlanEnd(
                  latinDigits(DateFormat.yMMMMEEEEd(lang).format(e)),
                ),
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.khatmaPlanRecalc,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ];
          return AlertDialog(
            title: Text(l10n.wirdGoalTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(l10n.wirdGoalModeDaily),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(l10n.wirdGoalModeKhatma),
                        ),
                      ],
                      selected: {khatmaMode},
                      onSelectionChanged: (s) =>
                          setState(() => khatmaMode = s.first),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...(khatmaMode ? khatma : daily),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: khatmaMode && end == null
                    ? null
                    : () => Navigator.pop(context, true),
                child: Text(l10n.ok),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    if (!khatmaMode) {
      await wirdStore.setGoal(unit, amount);
      return;
    }
    final chosen = end;
    if (chosen == null) return;
    // Même date que le plan en cours : rien à recalculer.
    if (wirdStore.planEnd == chosen && !wirdStore.planDone) return;
    final riwaya = appSettings.riwaya;
    final text = await quranRepository.load(riwaya);
    await wirdStore.setPlan(riwaya, chosen, text);
  }
}

/// Quantités proposées pour l'objectif quotidien.
const goalOptions = <WirdUnit, List<double>>{
  WirdUnit.pages: [1, 2, 3, 4, 5, 10, 20],
  WirdUnit.hizb: [0.25, 0.5, 1, 2, 4],
  WirdUnit.juz: [0.5, 1, 2, 3, 5],
  WirdUnit.verses: [5, 10, 20, 50, 100],
};

/// Saisie manuelle « j'ai lu de… à… » (par exemple sur un mushaf papier).
Future<void> showManualEntry(BuildContext context, Riwaya riwaya) async {
  final text = await quranRepository.load(riwaya);
  final divisions = await QuranDivisions.load(riwaya, text);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ManualEntryScreen(riwaya: riwaya, text: text, divisions: divisions),
    ),
  );
}

/// Liste des versets aimés ; un appui ouvre le verset dans le Coran.
Future<void> openLikedVerses(BuildContext context) async {
  final riwaya = appSettings.riwaya;
  final text = await quranRepository.load(riwaya);
  if (!context.mounted) return;
  final index = await Navigator.of(context).push<int>(
    MaterialPageRoute(
      builder: (_) => BookmarksScreen(riwaya: riwaya, text: text, liked: true),
    ),
  );
  if (index == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MushafReaderScreen(
        riwaya: riwaya,
        mode: ReaderMode.free,
        initialVerseIndex: index,
      ),
    ),
  );
}

/// Grande carte du wird : objectif du jour, endroit où reprendre,
/// avancement, bouton Continuer collé à la carte, et la khatma en cours.
class _WirdHero extends StatelessWidget {
  const _WirdHero({
    required this.riwaya,
    required this.khatma,
    required this.onEditGoal,
  });

  final Riwaya riwaya;
  final double khatma;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unit = wirdStore.unit;
    final ratio = wirdStore.todayRatio;
    final read = StringBuffer(
      '${formatRead(wirdStore.todayAmount, unit)} ${unitLabel(l10n, unit)}',
    );
    if (unit != WirdUnit.verses) {
      read.write(' · ${wirdStore.today.verses} ${l10n.unitVerses}');
    }
    final planEnd = wirdStore.planEnd;
    if (wirdStore.planNeedsRefresh) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => refreshKhatmaPlan().catchError((_) {}),
      );
    }
    final lang = Localizations.localeOf(context).languageCode;
    return HeroCard(
      colors: const [StyleColors.heroStart, StyleColors.heroEnd],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: HeroTexts(
                  title: l10n.wirdGoalToday(
                    formatAmount(wirdStore.amount),
                    unitLabel(l10n, unit),
                  ),
                  lines: [
                    WirdPosition(
                      riwaya: riwaya,
                      pos: wirdStore.position(riwaya),
                    ),
                    HeroLine(l10n.wirdReadToday(read.toString())),
                    if (planEnd != null)
                      HeroLine(
                        l10n.khatmaPlanEnd(
                          latinDigits(
                            DateFormat.yMMMMEEEEd(lang).format(planEnd),
                          ),
                        ),
                        bold: true,
                      ),
                    if (planEnd != null)
                      HeroLine(
                        wirdStore.planDone
                            ? l10n.khatmaPlanDone
                            : wirdStore.planDaysLeft == 0
                            ? l10n.khatmaPlanLate
                            : l10n.khatmaPlanDaysLeft(wirdStore.planDaysLeft),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ProgressRing(ratio: ratio),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              HeroIconButton(
                icon: Icons.tune,
                tooltip: l10n.wirdChangeGoal,
                onPressed: onEditGoal,
              ),
              const SizedBox(width: 6),
              HeroIconButton(
                icon: Icons.pause,
                tooltip: l10n.wirdPauseTitle,
                onPressed: () => showStreakPauseSheet(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HeroButton(
                  icon: Icons.play_arrow,
                  label: l10n.wirdContinue,
                  onPressed: () => openWird(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: HeroLine(
                  l10n.wirdKhatmaCurrent((khatma * 100).toStringAsFixed(1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: khatma.clamp(0, 1).toDouble(),
              minHeight: 5,
              color: ImtidadColors.lightGold,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rappel quotidien du wird et rappel du soir « série en danger ».
class _WirdReminders extends StatelessWidget {
  const _WirdReminders();

  Future<int?> _pick(BuildContext context, int minutes) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String at(int m) =>
        TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);
    Widget item({
      required IconData icon,
      required String title,
      required String sub,
      required bool on,
      required int minutes,
      required ValueChanged<bool> onChanged,
      required ValueChanged<int> onTime,
    }) => CompactBanner(
      icon: icon,
      color: SectionColors.wird,
      title: title,
      subtitle: sub,
      subtitleLines: 2,
      onTap: on
          ? () async {
              final m = await _pick(context, minutes);
              if (m != null) onTime(m);
            }
          : () => onChanged(true),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (on)
            IconButton(
              tooltip: l10n.hifzReminderChange,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.schedule, size: 20),
              onPressed: () async {
                final m = await _pick(context, minutes);
                if (m != null) onTime(m);
              },
            ),
          Switch(
            value: on,
            activeThumbColor: SectionColors.wird,
            onChanged: onChanged,
          ),
        ],
      ),
    );
    return Column(
      children: [
        item(
          icon: Icons.notifications_outlined,
          title: l10n.wirdReminder,
          sub: l10n.hifzReminderAt(at(wirdStore.remindMinutes)),
          on: wirdStore.remind,
          minutes: wirdStore.remindMinutes,
          onChanged: (v) => wirdStore.setReminders(remind: v),
          onTime: (m) => wirdStore.setReminders(remindMinutes: m),
        ),
        const SizedBox(height: 8),
        item(
          icon: Icons.local_fire_department_outlined,
          title: l10n.streakReminder,
          sub: l10n.streakReminderSub(at(wirdStore.streakMinutes)),
          on: wirdStore.remindStreak,
          minutes: wirdStore.streakMinutes,
          onChanged: (v) => wirdStore.setReminders(remindStreak: v),
          onTime: (m) => wirdStore.setReminders(streakMinutes: m),
        ),
      ],
    );
  }
}

/// « Sourate Nom (n), verset v » pour le verset d'index [index].
Future<String> wirdPlaceLabel(
  AppLocalizations l10n,
  Riwaya riwaya,
  int index,
) async {
  final text = await quranRepository.load(riwaya);
  final v = text.allVerses[index];
  return l10n.verseRef(suraName(v.sura), v.sura, v.number);
}

/// Choisir où le wird reprend (sourate, juz', hizb, page ou verset), par
/// exemple après une lecture dans un mushaf papier. La série et les
/// statistiques ne changent pas.
Future<void> chooseWirdStart(BuildContext context, Riwaya riwaya) async {
  final l10n = AppLocalizations.of(context);
  final text = await quranRepository.load(riwaya);
  final divisions = await QuranDivisions.load(riwaya, text);
  if (!context.mounted) return;
  final index = await showGoToSheet(
    context,
    riwaya: riwaya,
    text: text,
    divisions: divisions,
  );
  if (index == null) return;
  await wirdStore.setPosition(riwaya, index);
  if (!context.mounted) return;
  final place = await wirdPlaceLabel(l10n, riwaya, index);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(l10n.wirdStartChanged(place))));
}

/// Mettre la série en pause : aujourd'hui ou un des derniers jours manqués.
Future<void> showStreakPauseSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => ListenableBuilder(
      listenable: wirdStore,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final lang = Localizations.localeOf(context).languageCode;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        String label(DateTime d) {
          final diff = today.difference(d).inDays;
          if (diff == 0) return l10n.wirdPauseToday;
          if (diff == 1) return l10n.wirdPauseYesterday;
          return latinDigits(DateFormat.MMMEd(lang).format(d));
        }

        final days = wirdStore.pausableDays;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.wirdPauseTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(l10n.wirdPauseHelp),
                const SizedBox(height: 8),
                if (days.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(l10n.wirdPauseNone),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final d in days)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: wirdStore.isPaused(d),
                            title: Text(label(d)),
                            onChanged: (v) =>
                                wirdStore.setPaused(d, v ?? false),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Série du wird, discrète : la flamme et le nombre de jours, en haut de la
/// page Wird. Un appui ouvre la pause de la série.
class StreakBadge extends StatelessWidget {
  const StreakBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final n = wirdStore.streak;
    final paused = wirdStore.isPaused(DateTime.now());
    final color = n > 0
        ? SectionColors.streak
        : theme.colorScheme.onSurfaceVariant;
    final label = paused
        ? '${l10n.wirdStreak(n)} · ${l10n.wirdPausedToday}'
        : l10n.wirdStreak(n);
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => showStreakPauseSheet(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  n > 0
                      ? Icons.local_fire_department
                      : Icons.local_fire_department_outlined,
                  color: color,
                  size: 22,
                ),
                const SizedBox(width: 4),
                Text(
                  '$n',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (paused) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.pause_circle_outline, color: color, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
