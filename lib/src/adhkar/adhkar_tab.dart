import '../app/usage_stats.dart';
import '../app/device.dart';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../quran/quran_repository.dart';
import '../app/compact_ui.dart';
import 'adhkar_data.dart';
import 'adhkar_session_screen.dart';
import 'adhkar_store.dart';
import 'my_adhkar_screen.dart';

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
            final others = AdhkarMoment.values.where((x) => x != now);
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.tabAdhkar,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: SectionColors.adhkar,
                    ),
                  ),
                ),
                for (final m in [now, ...others]) ...[
                  _MomentCard(
                    moment: m,
                    items: data.forMoment(m),
                    highlighted: m == now,
                    done: adhkarStore.done(today, m),
                  ),
                  SizedBox(height: m == now ? 10 : 8),
                ],
                const MyMomentCards(),
                MiniStatRow(
                  children: [
                    MiniStat(
                      icon: adhkarStore.streak > 0
                          ? Icons.local_fire_department
                          : Icons.local_fire_department_outlined,
                      color: SectionColors.streak,
                      value: '${adhkarStore.streak}',
                      label: l10n.adhkarStreak,
                    ),
                    MiniStat(
                      icon: Icons.touch_app_outlined,
                      color: SectionColors.adhkar,
                      value: '${adhkarStore.tasbihTotal}',
                      label: l10n.tasbihTotal,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TasbihScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SectionTitle(l10n.quickAccess, color: SectionColors.adhkar),
                const SizedBox(height: 8),
                const MyAdhkarCard(),
                const SizedBox(height: 8),
                CompactBanner(
                  icon: Icons.touch_app_outlined,
                  color: SectionColors.adhkar,
                  title: l10n.tasbihTitle,
                  subtitle: l10n.tasbihSub,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TasbihScreen(),
                    ),
                  ),
                ),
                if (favorites.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SectionTitle(
                    l10n.adhkarFavorites,
                    color: SectionColors.adhkar,
                  ),
                  const SizedBox(height: 8),
                  for (final d in favorites)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          dense: true,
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
                    ),
                ],
                const SizedBox(height: 16),
                SectionTitle(
                  l10n.challengesAdhkar,
                  color: SectionColors.adhkar,
                ),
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
    final n = adhkarStore.doneCount(moment, items);
    final icon = moment == AdhkarMoment.morning
        ? Icons.wb_sunny_outlined
        : Icons.nights_stay_outlined;
    final status = done
        ? l10n.adhkarCompleted
        : n == 0
        ? l10n.adhkarCount(items.length)
        : l10n.adhkarDoneOf(n, items.length);
    final ratio = done ? 1.0 : (items.isEmpty ? 0.0 : n / items.length);
    if (!highlighted) {
      return CompactBanner(
        icon: icon,
        color: SectionColors.adhkar,
        title: momentTitle(l10n, moment),
        subtitle: status,
        onTap: () => openAdhkarSession(context, moment),
        trailing: Icon(
          done ? Icons.check_circle : Icons.play_circle_fill,
          size: 30,
          color: SectionColors.adhkar,
        ),
      );
    }
    return GestureDetector(
      onTap: () => openAdhkarSession(context, moment),
      child: HeroCard(
        colors: const [Color(0xFF9B4DE0), Color(0xFF6D28D9)],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 34, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: HeroTexts(
                    title: momentTitle(l10n, moment),
                    lines: [
                      HeroLine(done ? l10n.adhkarCount(items.length) : status),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ProgressRing(
                  ratio: ratio,
                  color: Colors.white,
                  size: 58,
                  label: done || items.isEmpty
                      ? null
                      : '${done ? items.length : n}/${items.length}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            HeroButton(
              icon: done ? Icons.check : Icons.play_arrow,
              label: done ? l10n.adhkarCompleted : l10n.startLabel,
              color: const Color(0xFF6D28D9),
              onPressed: () => openAdhkarSession(context, moment),
            ),
          ],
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
      final ok = await showPopupConfirm(
        context,
        icon: Icons.restart_alt,
        color: SectionColors.adhkar,
        text: l10n.tasbihResetConfirm,
        action: l10n.tasbihReset,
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
      builder: (context) => PopupDialog(
        icon: Icons.flag_outlined,
        color: SectionColors.adhkar,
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
    showPopupSheet<void>(
      context,
      title: l10n.tasbihOptions,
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
              SwitchListTile(
                value: adhkarStore.tasbihEvery33,
                activeThumbColor: SectionColors.adhkar,
                secondary: const Icon(Icons.notifications_active_outlined),
                title: Text(l10n.tasbihEvery33),
                onChanged: (v) => adhkarStore.setTasbihOptions(every33: v),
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
    showPopupSheet<void>(
      context,
      title: l10n.tasbihHistory,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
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
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.tasbih, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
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
          return _TasbihLayout(
            top: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Prend toute la place libre ; un texte plus long défile.
                const Flexible(child: _TasbihDhikrHeader()),
                const SizedBox(height: 12),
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
              ],
            ),
            counter: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: goal == 0 ? 0 : (count / goal).clamp(0, 1),
                  strokeWidth: 8,
                  color: SectionColors.adhkar,
                  backgroundColor: SectionColors.adhkar.withValues(alpha: 0.18),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Material(
                    shape: const CircleBorder(),
                    color: SectionColors.adhkar.withValues(
                      alpha: reached ? 1 : 0.16,
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () async {
                        final tap = await adhkarStore.tasbihTap();
                        if (!adhkarStore.tasbihVibrate) return;
                        switch (tap) {
                          case TasbihTap.goal:
                            await Device.alert();
                          case TasbihTap.mark33:
                            await Device.strong();
                          case TasbihTap.normal:
                            await Device.tap();
                        }
                      },
                      child: Center(
                        child: FittedBox(
                          child: Text(
                            goal == 0 ? '$count' : '$count / $goal',
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: reached ? Colors.white : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            bottom: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.undo),
                      label: Text(l10n.tasbihUndo),
                      onPressed: count > 0 ? adhkarStore.tasbihUndo : null,
                    ),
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

/// Écran du tasbih : le dhikr en haut, le rond au milieu, les boutons en bas.
///
/// Le rond a une taille fixe et sa propre place : le texte prend tout le
/// reste et ne passe jamais dessous. Si l'écran est trop bas pour tout
/// montrer, la page défile.
class _TasbihLayout extends StatelessWidget {
  const _TasbihLayout({
    required this.top,
    required this.counter,
    required this.bottom,
  });

  final Widget top;
  final Widget counter;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      // Avec un dhikr, on garde toujours quelques lignes de texte visibles.
      final base = adhkarStore.tasbihItem == null ? 500.0 : 640.0;
      final minHeight = base * textScale.clamp(1, 2);
      final height = box.maxHeight < minHeight ? minHeight : box.maxHeight;
      final diameter = (height * 0.24).clamp(130.0, 180.0);
      return SingleChildScrollView(
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: top),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SizedBox.square(dimension: diameter, child: counter),
                ),
                bottom,
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Dhikr en cours sur le tasbih, écrit en entier pour être lu en comptant,
/// et accès à la liste personnelle.
///
/// Écoute lui-même [adhkarStore] : placé en `const`, il ne serait pas
/// redessiné avec la page quand le dhikr choisi change.
class _TasbihDhikrHeader extends StatelessWidget {
  const _TasbihDhikrHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<AdhkarData>(
      future: AdhkarData.load(),
      builder: (context, snap) => ListenableBuilder(
        listenable: adhkarStore,
        builder: (context, _) {
          final item = adhkarStore.tasbihItem;
          final text = switch (item) {
            null => '',
            TasbihItem(addedByMe: true) => item.label ?? '',
            _ => _verified(snap.data, item.dhikrKey)?.ar ?? '',
          };
          final scale = adhkarStore.textScale;
          final myDhikr = TextButton.icon(
            icon: const Icon(Icons.format_list_bulleted, size: 18),
            label: Text(l10n.tasbihMyDhikr),
            onPressed: () => _showTasbihList(context, snap.data),
          );
          // Tasbih libre : aucun texte, seulement l'accès à la liste.
          if (item == null) return myDhikr;
          return Card(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: item.addedByMe
                      ? Text(
                          l10n.tasbihAddedByMe,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      : null,
                  trailing: myDhikr,
                ),
                if (text.isNotEmpty)
                  Flexible(
                    child: SingleChildScrollView(
                      key: ValueKey(item.id),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(
                          text,
                          textAlign: TextAlign.center,
                          textDirection: userTextDirection(text),
                          style: isArabicText(text)
                              ? TextStyle(
                                  fontFamily: dhikrFontFamily,
                                  fontSize: 24 * scale,
                                  height: 1.8,
                                  color: theme.colorScheme.onSurface,
                                )
                              : theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 20 * scale,
                                ),
                        ),
                      ),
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

Dhikr? _verified(AdhkarData? data, String? key) =>
    data?.items.where((d) => d.key == key).firstOrNull;

/// Liste personnelle : tasbih libre, dhikr choisis, ajouts.
Future<void> _showTasbihList(BuildContext context, AdhkarData? data) {
  final l10n = AppLocalizations.of(context);
  return showPopupSheet<void>(
    context,
    title: l10n.tasbihMyDhikr,
    builder: (sheet) => ListenableBuilder(
      listenable: adhkarStore,
      builder: (sheet, _) {
        final current = adhkarStore.tasbihItem;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  leading: Icon(
                    current == null
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: SectionColors.adhkar,
                  ),
                  title: Text(l10n.tasbihFree),
                  onTap: () {
                    adhkarStore.selectTasbihItem(null);
                    Navigator.pop(sheet);
                  },
                ),
                for (final item in adhkarStore.tasbihItems)
                  ListTile(
                    leading: Icon(
                      current?.id == item.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: SectionColors.adhkar,
                    ),
                    title: item.addedByMe
                        ? Text(item.label ?? '')
                        : Text(
                            _verified(data, item.dhikrKey)?.ar ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: dhikrFontFamily,
                              fontSize: 17,
                            ),
                          ),
                    subtitle: Text(
                      [
                        if (item.addedByMe) l10n.tasbihAddedByMe,
                        item.goal == 0 ? '∞' : '${item.goal}',
                      ].join(' · '),
                    ),
                    trailing: IconButton(
                      tooltip: l10n.tasbihRemove,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => adhkarStore.removeTasbihItem(item.id),
                    ),
                    onTap: () {
                      adhkarStore.selectTasbihItem(item);
                      Navigator.pop(sheet);
                    },
                  ),
                const Divider(),
                if (data != null)
                  ListTile(
                    leading: const Icon(Icons.verified_outlined),
                    title: Text(l10n.tasbihAddVerified),
                    onTap: () async {
                      final added = await _pickVerified(sheet, data);
                      if (added && sheet.mounted) Navigator.pop(sheet);
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(l10n.tasbihAddOwn),
                  onTap: () async {
                    final added = await _addOwn(sheet);
                    if (added && sheet.mounted) Navigator.pop(sheet);
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Choix dans la base vérifiée (adhkar qui ne sont pas des versets).
Future<bool> _pickVerified(BuildContext context, AdhkarData data) async {
  final l10n = AppLocalizations.of(context);
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  final dhikr = await showPopupSheet<Dhikr>(
    context,
    title: l10n.tasbihAddVerified,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final d in data.items)
              if (d.quran == null)
                ListTile(
                  title: Text(
                    d.ar,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: dhikrFontFamily,
                      fontSize: 17,
                    ),
                  ),
                  subtitle: Text(ar ? d.countAr : d.countEn),
                  onTap: () => Navigator.pop(sheet, d),
                ),
          ],
        ),
      ),
    ),
  );
  if (dhikr == null) return false;
  await adhkarStore.addTasbihItem(dhikrKey: dhikr.key, goal: dhikr.count);
  return true;
}

/// Ajout d'un dhikr écrit par l'utilisateur, avec son objectif.
Future<bool> _addOwn(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final label = TextEditingController();
  final goal = TextEditingController(text: '33');
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => PopupDialog(
      icon: Icons.edit_outlined,
      color: SectionColors.adhkar,
      title: Text(l10n.tasbihAddOwn),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: label,
            autofocus: true,
            maxLength: 120,
            decoration: InputDecoration(labelText: l10n.tasbihOwnLabel),
          ),
          TextField(
            controller: goal,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(labelText: l10n.tasbihGoalField),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, label.text.trim().isNotEmpty),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
  final text = label.text.trim();
  final g = int.tryParse(goal.text) ?? 0;
  label.dispose();
  goal.dispose();
  if (ok != true || text.isEmpty) return false;
  await adhkarStore.addTasbihItem(label: text, goal: g);
  return true;
}
