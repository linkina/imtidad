import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../quran/quran_repository.dart';
import '../tabs/home_tab.dart' show StatTile, TintedIcon;
import 'adhkar_data.dart';
import 'adhkar_session_screen.dart';
import 'adhkar_store.dart';

/// Moment proposé maintenant, d'après l'heure de l'Asr si une ville est
/// choisie.
AdhkarMoment currentMoment(DateTime now) {
  final city = prayerSettings.city;
  DateTime? asr;
  if (city != null) {
    try {
      final t = computeWithSettings(
        city,
        todayIn(city, now),
        prayerSettings,
      )[PrayerName.asr];
      asr = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    } catch (_) {}
  }
  return momentAt(now, asr: asr);
}

/// Onglet Adhkar : séances du matin et du soir, tasbih, favoris.
class AdhkarTab extends StatelessWidget {
  const AdhkarTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return FutureBuilder(
      future: AdhkarData.load(),
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: Listenable.merge([adhkarStore, appSettings]),
          builder: (context, _) {
            final today = adhkarStore.today;
            final now = currentMoment(DateTime.now());
            final favorites = [
              for (final k in adhkarStore.favorites) ?data.byKey(k),
            ];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final m in [
                  now,
                  ...AdhkarMoment.values.where((x) => x != now),
                ]) ...[
                  _MomentCard(
                    moment: m,
                    items: data.forMoment(m),
                    highlighted: m == now,
                    done: adhkarStore.done(today, m),
                  ),
                  const SizedBox(height: 8),
                ],
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    StatTile(
                      Icons.local_fire_department_outlined,
                      l10n.adhkarStreak,
                      l10n.streakDays(adhkarStore.streak),
                      color: SectionColors.adhkar,
                    ),
                    StatTile(
                      Icons.touch_app_outlined,
                      l10n.tasbihTotal,
                      '${adhkarStore.tasbihTotal}',
                      color: SectionColors.adhkar,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const TintedIcon(
                      Icons.touch_app_outlined,
                      SectionColors.adhkar,
                    ),
                    title: Text(l10n.tasbihTitle),
                    subtitle: Text(l10n.tasbihSub),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TasbihScreen(),
                      ),
                    ),
                  ),
                ),
                if (favorites.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
                    child: Text(
                      l10n.adhkarFavorites,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  for (final d in favorites)
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.star,
                          color: ImtidadColors.gold,
                        ),
                        title: Text(
                          d.introAr ?? d.ar,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: dhikrFontFamily,
                            fontSize: 18,
                          ),
                        ),
                        subtitle: Text(
                          d.en,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _openOne(context, d),
                      ),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
                  child: Text(
                    l10n.adhkarOtherMoments,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.schedule),
                    title: Text(l10n.adhkarOtherMomentsList),
                    subtitle: Text(l10n.sectionSoon),
                    enabled: false,
                  ),
                ),
                const SizedBox(height: 16),
                Text(l10n.challengesAdhkar, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const ChallengesLink(tab: ChallengeTab.adhkar),
                const SizedBox(height: 16),
                Text(
                  l10n.adhkarSourceNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openOne(BuildContext context, Dhikr d) async {
    final text = await quranRepository.load(appSettings.riwaya);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            actions: [
              ListenableBuilder(
                listenable: adhkarStore,
                builder: (context, _) => IconButton(
                  icon: Icon(
                    adhkarStore.isFavorite(d) ? Icons.star : Icons.star_border,
                    color: adhkarStore.isFavorite(d)
                        ? ImtidadColors.gold
                        : null,
                  ),
                  onPressed: () => adhkarStore.toggleFavorite(d),
                ),
              ),
              const AdhkarDisplayButton(),
            ],
          ),
          body: ListenableBuilder(
            listenable: adhkarStore,
            builder: (context, _) => DhikrView(dhikr: d, text: text),
          ),
        ),
      ),
    );
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({
    required this.moment,
    required this.items,
    required this.highlighted,
    required this.done,
  });

  final AdhkarMoment moment;
  final List<Dhikr> items;
  final bool highlighted;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final n = adhkarStore.doneCount(moment, items);
    final icon = moment == AdhkarMoment.morning
        ? Icons.wb_sunny_outlined
        : Icons.nights_stay_outlined;
    final fg = highlighted ? Colors.white : theme.colorScheme.onSurface;
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      color: highlighted ? null : theme.cardTheme.color,
      child: Ink(
        decoration: highlighted
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF9B4DE0), Color(0xFF6D28D9)],
                ),
              )
            : null,
        child: InkWell(
          onTap: () => openAdhkarSession(context, moment),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 36,
                  color: highlighted ? Colors.white : SectionColors.adhkar,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        momentTitle(l10n, moment),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: items.isEmpty ? 0 : n / items.length,
                          color: highlighted
                              ? Colors.white
                              : SectionColors.adhkar,
                          backgroundColor: highlighted
                              ? Colors.white30
                              : SectionColors.adhkar.withValues(alpha: 0.18),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        done
                            ? l10n.adhkarCompleted
                            : n == 0
                            ? l10n.adhkarCount(items.length)
                            : l10n.adhkarDoneOf(n, items.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: fg.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  done ? Icons.check_circle : Icons.play_circle_fill,
                  size: 32,
                  color: highlighted ? Colors.white : SectionColors.adhkar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tasbih libre : un compteur sans texte, avec un objectif au choix,
/// des tours, un bouton -1 et l'historique par jour.
class TasbihScreen extends StatelessWidget {
  const TasbihScreen({super.key});

  /// Objectifs proposés (0 : sans objectif) ; « Autre » en ajoute un libre.
  static const goals = [33, 99, 100, 313, 1000, 0];

  Future<void> _reset(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    if (adhkarStore.tasbihConfirmReset && adhkarStore.tasbihCount > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.tasbihResetConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.tasbihReset),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await adhkarStore.tasbihReset();
  }

  Future<void> _customGoal(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final goal = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tasbihGoalOther),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: InputDecoration(hintText: l10n.tasbihGoalHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    controller.dispose();
    if (goal != null && goal > 0) await adhkarStore.setTasbihGoal(goal);
  }

  void _options(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: adhkarStore,
        builder: (context, _) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                value: adhkarStore.tasbihVibrate,
                activeThumbColor: SectionColors.adhkar,
                secondary: const Icon(Icons.vibration),
                title: Text(l10n.tasbihVibrate),
                onChanged: (v) => adhkarStore.setTasbihOptions(vibrate: v),
              ),
              SwitchListTile(
                value: adhkarStore.tasbihConfirmReset,
                activeThumbColor: SectionColors.adhkar,
                secondary: const Icon(Icons.restart_alt),
                title: Text(l10n.tasbihConfirmReset),
                onChanged: (v) => adhkarStore.setTasbihOptions(confirmReset: v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _history(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final history = adhkarStore.tasbihHistory;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  l10n.tasbihHistory,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (history.isEmpty)
                ListTile(title: Text(l10n.tasbihHistoryEmpty))
              else
                for (final (day, count) in history)
                  ListTile(
                    dense: true,
                    title: Text(
                      latinDigits(DateFormat.yMMMMEEEEd(lang).format(day)),
                    ),
                    trailing: Text(
                      '$count',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tasbihTitle),
        actions: [
          IconButton(
            tooltip: l10n.tasbihHistory,
            icon: const Icon(Icons.history),
            onPressed: () => _history(context),
          ),
          IconButton(
            tooltip: l10n.tasbihOptions,
            icon: const Icon(Icons.tune),
            onPressed: () => _options(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: adhkarStore,
        builder: (context, _) {
          final goal = adhkarStore.tasbihGoal;
          final count = adhkarStore.tasbihCount;
          final reached = goal > 0 && count >= goal;
          final custom = goal > 0 && !goals.contains(goal);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final g in goals)
                      ChoiceChip(
                        label: Text(g == 0 ? '∞' : '$g'),
                        selected: goal == g,
                        onSelected: (_) => adhkarStore.setTasbihGoal(g),
                      ),
                    ChoiceChip(
                      label: Text(custom ? '$goal' : l10n.tasbihGoalOther),
                      selected: custom,
                      onSelected: (_) => _customGoal(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (goal > 0) l10n.tasbihRounds(adhkarStore.tasbihRounds),
                    l10n.tasbihTodayLine(
                      adhkarStore.tasbihOn(adhkarStore.today),
                    ),
                    l10n.tasbihTotalLine(adhkarStore.tasbihTotal),
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: 240,
                      height: 240,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: goal == 0 ? 0 : (count / goal).clamp(0, 1),
                            strokeWidth: 10,
                            color: SectionColors.adhkar,
                            backgroundColor: SectionColors.adhkar.withValues(
                              alpha: 0.18,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Material(
                              shape: const CircleBorder(),
                              color: SectionColors.adhkar.withValues(
                                alpha: reached ? 1 : 0.16,
                              ),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () async {
                                  final hit = await adhkarStore.tasbihTap();
                                  if (!adhkarStore.tasbihVibrate) return;
                                  if (hit) {
                                    await HapticFeedback.heavyImpact();
                                  } else {
                                    await HapticFeedback.selectionClick();
                                  }
                                },
                                child: Center(
                                  child: Text(
                                    goal == 0 ? '$count' : '$count / $goal',
                                    textDirection: TextDirection.ltr,
                                    style: theme.textTheme.displaySmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: reached ? Colors.white : null,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.undo),
                      label: Text(l10n.tasbihUndo),
                      onPressed: count > 0 ? adhkarStore.tasbihUndo : null,
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.restart_alt),
                      label: Text(l10n.tasbihReset),
                      onPressed: count > 0 || adhkarStore.tasbihRounds > 0
                          ? () => _reset(context)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.tasbihHint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
