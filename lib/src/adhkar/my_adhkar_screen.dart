import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import 'adhkar_data.dart' show dhikrFontFamily;
import '../tabs/home_tab.dart' show TintedIcon;
import 'adhkar_store.dart';

/// Écrit en arabe ? (pour le sens du texte saisi par l'utilisateur).
bool _isArabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

TextDirection _dirOf(String s) =>
    _isArabic(s) ? TextDirection.rtl : TextDirection.ltr;

String myPlaceLabel(AppLocalizations l10n, MyDhikrPlace p) => switch (p) {
  MyDhikrPlace.free => l10n.myPlaceFree,
  MyDhikrPlace.morning => l10n.myPlaceMorning,
  MyDhikrPlace.evening => l10n.myPlaceEvening,
  MyDhikrPlace.sleep => l10n.myPlaceSleep,
  MyDhikrPlace.waking => l10n.myPlaceWaking,
};

/// Titre d'une séance de « Mes adkar » (toutes, ou celles d'un moment sans
/// adhkar vérifiés : avant de dormir, au réveil).
String mySessionTitle(AppLocalizations l10n, MyDhikrPlace? p) => switch (p) {
  MyDhikrPlace.sleep => l10n.myAdhkarSleepTitle,
  MyDhikrPlace.waking => l10n.myAdhkarWakingTitle,
  _ => l10n.myAdhkarTitle,
};

/// Encadré « Mes adkar » de l'onglet Adhkar : combien il y en a et
/// l'avancement du jour. Ouvre la page avec tous les adkar de l'utilisateur.
class MyAdhkarCard extends StatelessWidget {
  const MyAdhkarCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = adhkarStore.myAdhkar;
    return Card(
      child: ListTile(
        leading: const TintedIcon(Icons.edit_note, SectionColors.adhkar),
        title: Text(l10n.myAdhkarTitle),
        subtitle: Text(
          items.isEmpty
              ? l10n.myAdhkarEmpty
              : '${l10n.myAdhkarCardSub(items.length)} · '
                    '${l10n.adhkarDoneOf(adhkarStore.myDoneCount(), items.length)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MyAdhkarListScreen()),
        ),
      ),
    );
  }
}

/// Page « Mes adkar » : tous les adkar écrits par l'utilisateur, rangés par
/// moment, avec leur avancement du jour et leurs avantages.
class MyAdhkarListScreen extends StatelessWidget {
  const MyAdhkarListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myAdhkarTitle)),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: SectionColors.adhkar,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(l10n.myAdhkarAdd),
        onPressed: () => showMyDhikrEditor(context),
      ),
      body: ListenableBuilder(
        listenable: adhkarStore,
        builder: (context, _) {
          final items = adhkarStore.myAdhkar;
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  l10n.myAdhkarEmpty,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Text(
                  l10n.adhkarDoneOf(adhkarStore.myDoneCount(), items.length),
                  style: theme.textTheme.labelLarge,
                ),
              ),
              for (final place in MyDhikrPlace.values)
                if ([
                      for (final (i, item) in items.indexed)
                        if (item.place == place) (i, item),
                    ]
                    case final group when group.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                    child: Text(
                      myPlaceLabel(l10n, place),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  for (final (i, item) in group)
                    _MyDhikrTile(index: i, item: item),
                ],
            ],
          );
        },
      ),
    );
  }
}

/// Un dhikr de l'utilisateur dans la page « Mes adkar » : texte complet,
/// avantages, avancement du jour. Un appui ouvre la séance à ce dhikr.
class _MyDhikrTile extends StatelessWidget {
  const _MyDhikrTile({required this.index, required this.item});

  final int index;
  final TasbihItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final label = item.label ?? '';
    final fadl = item.fadl ?? '';
    final done = adhkarStore.myCount(item) >= item.times;
    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.check_circle : Icons.edit_note,
          color: SectionColors.adhkar,
        ),
        title: Text(
          label,
          textDirection: _dirOf(label),
          style: _isArabic(label)
              ? const TextStyle(fontFamily: dhikrFontFamily, fontSize: 18)
              : null,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fadl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  fadl,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: _dirOf(fadl),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 4),
            Text(l10n.myAdhkarToday(adhkarStore.myCount(item), item.times)),
          ],
        ),
        trailing: IconButton(
          tooltip: l10n.myAdhkarEdit,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => showMyDhikrEditor(context, item: item),
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MyAdhkarSessionScreen(initialIndex: index),
          ),
        ),
      ),
    );
  }
}

/// Cartes « Avant de dormir » et « Au réveil » de l'onglet Adhkar, faites
/// des adkar de l'utilisateur (pas encore d'adhkar vérifiés pour ces
/// moments). Rien tant qu'il n'en a rangé aucun là.
class MyMomentCards extends StatelessWidget {
  const MyMomentCards({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        for (final (place, icon) in [
          (MyDhikrPlace.sleep, Icons.bedtime_outlined),
          (MyDhikrPlace.waking, Icons.alarm_on_outlined),
        ])
          if (adhkarStore.myAdhkarAt(place) case final items
              when items.isNotEmpty)
            Card(
              child: ListTile(
                leading: Icon(icon, color: SectionColors.adhkar),
                title: Text(mySessionTitle(l10n, place)),
                subtitle: Text(
                  l10n.adhkarDoneOf(
                    items
                        .where((i) => adhkarStore.myCount(i) >= i.times)
                        .length,
                    items.length,
                  ),
                ),
                trailing: const Icon(
                  Icons.play_circle_fill,
                  color: SectionColors.adhkar,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MyAdhkarSessionScreen(place: place),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// Ajout ou modification d'un dhikr de « Mes adkar » : texte, nombre de
/// fois, avantages ou récompense. Renvoie true si quelque chose a changé.
Future<bool> showMyDhikrEditor(BuildContext context, {TasbihItem? item}) async {
  final l10n = AppLocalizations.of(context);
  final text = TextEditingController(text: item?.label ?? '');
  final times = TextEditingController(text: '${item?.times ?? 1}');
  final fadl = TextEditingController(text: item?.fadl ?? '');
  var place = item?.place ?? MyDhikrPlace.free;
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item == null ? l10n.myAdhkarAdd : l10n.myAdhkarEdit,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: text,
                autofocus: item == null,
                minLines: 2,
                maxLines: 6,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: l10n.myAdhkarText,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: times,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                decoration: InputDecoration(
                  labelText: l10n.myAdhkarCount,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.myAdhkarPlace,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in MyDhikrPlace.values)
                    ChoiceChip(
                      label: Text(myPlaceLabel(l10n, p)),
                      selected: place == p,
                      onSelected: (_) => setSheet(() => place = p),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: fadl,
                minLines: 2,
                maxLines: 8,
                maxLength: 2000,
                decoration: InputDecoration(
                  labelText: l10n.myAdhkarFadl,
                  hintText: l10n.myAdhkarFadlHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (item != null)
                    TextButton(
                      onPressed: () => Navigator.pop(context, 'delete'),
                      child: Text(l10n.myAdhkarDelete),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (text.text.trim().isEmpty) return;
                      Navigator.pop(context, 'save');
                    },
                    child: Text(l10n.myAdhkarSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final label = text.text.trim();
  final n = int.tryParse(times.text) ?? 1;
  final benefits = fadl.text.trim();
  text.dispose();
  times.dispose();
  fadl.dispose();
  if (!context.mounted) return false;
  if (result == 'delete' && item != null) {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.myAdhkarDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myAdhkarDelete),
          ),
        ],
      ),
    );
    if (sure != true) return false;
    await adhkarStore.removeTasbihItem(item.id);
    return true;
  }
  if (result != 'save' || label.isEmpty) return false;
  final goal = n < 1 ? 1 : n;
  if (item == null) {
    await adhkarStore.addTasbihItem(
      label: label,
      goal: goal,
      fadl: benefits,
      place: place,
      select: false,
    );
  } else {
    await adhkarStore.updateTasbihItem(
      item.id,
      label: label,
      goal: goal,
      fadl: benefits,
      place: place,
    );
  }
  return true;
}

/// Séance « Mes adkar » : un dhikr par page, compteur et flèches.
class MyAdhkarSessionScreen extends StatefulWidget {
  const MyAdhkarSessionScreen({super.key, this.initialIndex = 0, this.place});

  final int initialIndex;

  /// Seulement les adkar rangés à cet endroit (null : tous).
  final MyDhikrPlace? place;

  @override
  State<MyAdhkarSessionScreen> createState() => _MyAdhkarSessionScreenState();
}

class _MyAdhkarSessionScreenState extends State<MyAdhkarSessionScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _go(int delta) => _pages.animateToPage(
    _index + delta,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  Future<void> _tap(TasbihItem item, int total) async {
    final finished = await adhkarStore.myIncrement(item);
    if (finished) {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted && _index < total - 1) await _go(1);
    } else {
      await HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: adhkarStore,
      builder: (context, _) {
        final place = widget.place;
        final items = place == null
            ? adhkarStore.myAdhkar
            : adhkarStore.myAdhkarAt(place);
        final title = mySessionTitle(l10n, place);
        if (items.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.myAdhkarEmpty),
            ),
          );
        }
        final index = _index.clamp(0, items.length - 1);
        final item = items[index];
        final count = adhkarStore.myCount(item);
        final done = items
            .where((i) => adhkarStore.myCount(i) >= i.times)
            .length;
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: l10n.myAdhkarEdit,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showMyDhikrEditor(context, item: item),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: done / items.length,
                          color: SectionColors.adhkar,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.adhkarDoneOf(done, items.length),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: items.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => MyDhikrBody(
                    text: items[i].label ?? '',
                    fadl: items[i].fadl ?? '',
                    times: items[i].times,
                    position: l10n.adhkarPosition(i + 1, items.length),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    children: [
                      IconButton.outlined(
                        tooltip: l10n.myAdhkarPrevious,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: index > 0 ? () => _go(-1) : null,
                      ),
                      Expanded(
                        child: _MyCounter(
                          count: count,
                          goal: item.times,
                          onTap: () => _tap(item, items.length),
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: l10n.myAdhkarNext,
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: index < items.length - 1
                            ? () => _go(1)
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Texte d'un dhikr écrit par l'utilisateur et ses avantages. Sert dans
/// « Mes adkar » et à la fin des séances du matin et du soir ([mine] :
/// marqué « Ajouté par moi »).
class MyDhikrBody extends StatelessWidget {
  const MyDhikrBody({
    super.key,
    required this.text,
    required this.fadl,
    required this.times,
    this.position,
    this.mine = false,
  });

  final String text;
  final String fadl;
  final int times;
  final String? position;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final arabic = _isArabic(text);
    final scale = adhkarStore.textScale;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            if (position != null)
              Text(position!, style: theme.textTheme.labelMedium),
            const Spacer(),
            if (mine) ...[
              Chip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.edit_note, size: 18),
                label: Text(l10n.tasbihAddedByMe),
              ),
              const SizedBox(width: 6),
            ],
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(l10n.adhkarTimes(times)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          textDirection: _dirOf(text),
          style: arabic
              ? TextStyle(
                  fontFamily: dhikrFontFamily,
                  fontSize: 26 * scale,
                  height: 1.9,
                  color: theme.colorScheme.onSurface,
                )
              : theme.textTheme.titleLarge?.copyWith(fontSize: 22 * scale),
        ),
        if (fadl.isNotEmpty) ...[
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.volunteer_activism_outlined,
                        color: SectionColors.adhkar,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.myAdhkarFadl,
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    fadl,
                    textDirection: _dirOf(fadl),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Gros bouton rond du compteur (comme dans les séances du matin et du
/// soir).
class _MyCounter extends StatelessWidget {
  const _MyCounter({
    required this.count,
    required this.goal,
    required this.onTap,
  });

  final int count;
  final int goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final complete = count >= goal;
    return Center(
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: goal == 0 ? 0 : count / goal,
              strokeWidth: 6,
              color: SectionColors.adhkar,
              backgroundColor: SectionColors.adhkar.withValues(alpha: 0.18),
            ),
            Padding(
              padding: const EdgeInsets.all(9),
              child: Material(
                shape: const CircleBorder(),
                color: complete
                    ? SectionColors.adhkar
                    : SectionColors.adhkar.withValues(alpha: 0.16),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: complete ? null : onTap,
                  child: Center(
                    child: complete
                        ? const Icon(Icons.check, color: Colors.white, size: 36)
                        : Text(
                            '$count / $goal',
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
