import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_session_screen.dart' show momentTitle;
import '../adhkar/adhkar_store.dart';
import '../adhkar/adhkar_tab.dart' show currentMoment;
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../wird/wird_store.dart';
import 'home_widget_sync.dart';

/// Réglages › Widgets : aperçu de chaque widget, bouton pour l'ajouter à
/// l'écran d'accueil et options.
class WidgetsScreen extends StatefulWidget {
  const WidgetsScreen({super.key, this.clock});

  /// Horloge (tests).
  final DateTime Function()? clock;

  @override
  State<WidgetsScreen> createState() => _WidgetsScreenState();
}

class _WidgetsScreenState extends State<WidgetsScreen> {
  final _goal = TextEditingController();
  Set<String> _doneToday = const {};

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    HomeWidgetSync.goalsDone(_now()).then((d) {
      if (mounted) setState(() => _doneToday = d);
    });
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _add(ImtidadWidget w) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (await HomeWidgetSync.canPin()) {
      try {
        await HomeWidgetSync.pin(w);
        return;
      } catch (_) {
        // Le téléphone a refusé : on explique comment faire à la main.
      }
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.widgetAddManual)));
  }

  Future<void> _addGoal() async {
    await appSettings.addWidgetGoal(_goal.text);
    _goal.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([appSettings, wirdStore, adhkarStore]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.widgetsTitle)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              l10n.widgetsHelp,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final w in ImtidadWidget.values) ...[
              _WidgetCard(
                widget: w,
                now: _now(),
                onAdd: () => _add(w),
                options: switch (w) {
                  ImtidadWidget.large => _largeOptions(l10n),
                  ImtidadWidget.goals => _goalOptions(l10n),
                  _ => null,
                },
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _switch(String label, String option) => SwitchListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    value: appSettings.widgetOption(option),
    onChanged: (v) => appSettings.setWidgetOption(option, v),
  );

  Widget _largeOptions(AppLocalizations l10n) => Column(
    children: [
      _switch(l10n.widgetShowHijri, 'hijri'),
      _switch(l10n.widgetShowToday, 'today'),
      _switch(l10n.widgetShowStreak, 'streak'),
    ],
  );

  Widget _goalOptions(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final mine = appSettings.widgetGoals;
    final autoCount = [
      'goalWird',
      'goalMorning',
      'goalEvening',
    ].where(appSettings.widgetOption).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.widgetGoalsAuto, style: theme.textTheme.titleSmall),
        _switch(l10n.wirdTodayTitle, 'goalWird'),
        _switch(momentTitle(l10n, AdhkarMoment.morning), 'goalMorning'),
        _switch(momentTitle(l10n, AdhkarMoment.evening), 'goalEvening'),
        const SizedBox(height: 8),
        Text(l10n.widgetGoalsMine, style: theme.textTheme.titleSmall),
        for (final (id, label) in mine)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              _doneToday.contains(id)
                  ? Icons.check_box
                  : Icons.check_box_outline_blank,
              color: _doneToday.contains(id) ? ImtidadColors.gold : null,
            ),
            title: Text(label),
            subtitle: _doneToday.contains(id)
                ? Text(l10n.widgetDoneToday)
                : null,
            trailing: IconButton(
              tooltip: l10n.myAdhkarDelete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => appSettings.removeWidgetGoal(id),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _goal,
                maxLength: 40,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addGoal(),
                decoration: InputDecoration(
                  labelText: l10n.widgetGoalAdd,
                  hintText: l10n.widgetGoalHint,
                  counterText: '',
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: l10n.widgetGoalAdd,
              icon: const Icon(Icons.add),
              onPressed: _addGoal,
            ),
          ],
        ),
        if (autoCount + mine.length > 6) ...[
          const SizedBox(height: 6),
          Text(
            l10n.widgetGoalsMax,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Carte d'un widget : aperçu, nom, description, bouton et options.
class _WidgetCard extends StatelessWidget {
  const _WidgetCard({
    required this.widget,
    required this.now,
    required this.onAdd,
    this.options,
  });

  final ImtidadWidget widget;
  final DateTime now;
  final VoidCallback onAdd;
  final Widget? options;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (name, desc, cols, rows) = switch (widget) {
      ImtidadWidget.small => (l10n.widgetSmallName, l10n.widgetSmallDesc, 2, 1),
      ImtidadWidget.medium => (
        l10n.widgetMediumName,
        l10n.widgetMediumDesc,
        4,
        1,
      ),
      ImtidadWidget.large => (l10n.widgetLargeName, l10n.widgetLargeDesc, 4, 2),
      ImtidadWidget.adhkar => (
        l10n.widgetAdhkarName,
        l10n.widgetAdhkarDesc,
        3,
        1,
      ),
      ImtidadWidget.tasbih => (
        l10n.widgetTasbihName,
        l10n.widgetTasbihDesc,
        2,
        2,
      ),
      ImtidadWidget.goals => (l10n.widgetGoalsName, l10n.widgetGoalsDesc, 4, 3),
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) => Align(
                alignment: AlignmentDirectional.centerStart,
                child: SizedBox(
                  width: c.maxWidth * cols / 4,
                  height: rows * 64.0 + (rows - 1) * 8,
                  child: WidgetPreview(widget: widget, now: now),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '$desc · $cols × $rows',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.add_to_home_screen),
                  label: Text(l10n.widgetAdd),
                  onPressed: onAdd,
                ),
              ],
            ),
            if (options != null) ...[const Divider(height: 20), options!],
          ],
        ),
      ),
    );
  }
}

/// Aperçu d'un widget, dessiné avec les données du moment (proche de ce
/// qu'affiche le widget sur l'écran d'accueil).
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({super.key, required this.widget, required this.now});

  final ImtidadWidget widget;
  final DateTime now;

  static const _gold = ImtidadColors.lightGold;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final city = prayerSettings.city;
    String prayer = l10n.cityNone;
    String left = '';
    DayPrayers? today;
    PrayerName? nextName;
    if (city != null) {
      DayPrayers compute(DateTime d) =>
          computeWithSettings(city, d, prayerSettings);
      final (p, at) = nextPrayer(city, now, compute);
      today = compute(todayIn(city, now));
      nextName = p;
      prayer = '${prayerLabel(l10n, p)} ${hhmm(at)}';
      left = remaining(l10n, at.difference(now));
    }
    final ratio = wirdStore.todayRatio.clamp(0, 1).toDouble();
    const white = TextStyle(color: Colors.white);
    final bold = white.copyWith(fontWeight: FontWeight.bold, fontSize: 15);
    final soft = white.copyWith(color: Colors.white70, fontSize: 12);
    final goldText = white.copyWith(
      color: _gold,
      fontWeight: FontWeight.bold,
      fontSize: 13,
    );
    Widget bar(double v) => ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: v,
        minHeight: 5,
        color: _gold,
        backgroundColor: Colors.white30,
      ),
    );
    final Widget child = switch (widget) {
      ImtidadWidget.small => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(prayer, style: bold, maxLines: 1),
          Text(left, style: goldText),
        ],
      ),
      ImtidadWidget.medium => Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(prayer, style: bold, maxLines: 1),
                Text(left, style: goldText),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.wirdTodayTitle, style: soft, maxLines: 1),
                const SizedBox(height: 4),
                bar(ratio),
              ],
            ),
          ),
        ],
      ),
      ImtidadWidget.large => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                'امتداد',
                style: goldText.copyWith(fontFamily: 'Aref Ruqaa'),
              ),
              const Spacer(),
              if (appSettings.widgetOption('hijri'))
                Text(
                  hijriDateLabel(now, lang, appSettings.hijriAdjust),
                  style: soft,
                ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(prayer, style: bold, maxLines: 1)),
              Text(left, style: goldText),
            ],
          ),
          if (today != null && appSettings.widgetOption('today'))
            Row(
              children: [
                for (final p in PrayerName.values)
                  if (p != PrayerName.sunrise)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            prayerLabel(l10n, p),
                            maxLines: 1,
                            style: soft.copyWith(
                              fontSize: 10,
                              color: p == nextName ? _gold : null,
                            ),
                          ),
                          Text(
                            hhmm(today[p]),
                            style: white.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: p == nextName ? _gold : null,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          Row(
            children: [
              Expanded(child: bar(ratio)),
              if (appSettings.widgetOption('streak')) ...[
                const SizedBox(width: 10),
                const Icon(Icons.local_fire_department, color: _gold, size: 16),
                Text('${wirdStore.streak}', style: bold),
              ],
            ],
          ),
        ],
      ),
      ImtidadWidget.adhkar => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(momentTitle(l10n, currentMoment(now)), style: bold),
          const SizedBox(height: 6),
          bar(adhkarStore.done(adhkarStore.today, currentMoment(now)) ? 1 : 0),
        ],
      ),
      ImtidadWidget.tasbih => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${adhkarStore.tasbihCount}',
            style: bold.copyWith(fontSize: 30),
          ),
          if (adhkarStore.tasbihGoal > 0)
            Text('/ ${adhkarStore.tasbihGoal}', style: goldText),
        ],
      ),
      ImtidadWidget.goals => _GoalsPreview(now: now, style: white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [StyleColors.heroStart, ImtidadColors.emerald],
        ),
      ),
      child: DefaultTextStyle.merge(style: white, child: child),
    );
  }
}

class _GoalsPreview extends StatelessWidget {
  const _GoalsPreview({required this.now, required this.style});

  final DateTime now;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = adhkarStore.today;
    final rows = <(String, bool)>[
      if (appSettings.widgetOption('goalWird'))
        (l10n.wirdTodayTitle, wirdStore.todayRatio >= 1),
      for (final (m, o) in [
        (AdhkarMoment.morning, 'goalMorning'),
        (AdhkarMoment.evening, 'goalEvening'),
      ])
        if (appSettings.widgetOption(o))
          (momentTitle(l10n, m), adhkarStore.done(today, m)),
      for (final (_, label) in appSettings.widgetGoals) (label, false),
    ].take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.widgetGoalsName,
          style: style.copyWith(
            color: ImtidadColors.lightGold,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        for (final (label, done) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1.5),
            child: Row(
              children: [
                Icon(
                  done ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 18,
                  color: done ? ImtidadColors.lightGold : Colors.white70,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
