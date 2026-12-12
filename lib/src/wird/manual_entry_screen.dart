import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../hifz/hifz_setup_screen.dart' show passageLabel, showPassageDialog;
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'wird_store.dart';

/// Un passage saisi : plage de versets (index globaux) et son libellé.
class _Passage {
  const _Passage(this.first, this.last, this.label);

  final int first;
  final int last;
  final String label;
}

enum _By { verses, pages, juz }

/// Saisie manuelle (« أضف قراءة ») : ce qui a été lu hors de l'app, en
/// plusieurs passages, aujourd'hui ou jusqu'à 7 jours en arrière.
class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({
    super.key,
    required this.riwaya,
    required this.text,
    this.divisions,
  });

  final Riwaya riwaya;
  final QuranText text;
  final QuranDivisions? divisions;

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  int _daysAgo = 0;
  final _passages = <_Passage>[];

  DateTime get _date {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - _daysAgo);
  }

  Set<int> get _indexes => {
    for (final p in _passages)
      for (var i = p.first; i <= p.last; i++) i,
  };

  String _dayLabel(AppLocalizations l10n, int n) => switch (n) {
    0 => l10n.manualToday,
    1 => l10n.manualYesterday,
    _ => l10n.manualDaysAgo(n),
  };

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final by = await showModalBottomSheet<_By>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (b, icon, label) in [
              (_By.verses, Icons.format_list_numbered, l10n.manualByVerses),
              (_By.pages, Icons.menu_book_outlined, l10n.manualByPages),
              if (widget.divisions != null)
                (_By.juz, Icons.auto_stories_outlined, l10n.manualByJuz),
            ])
              ListTile(
                leading: Icon(icon, color: SectionColors.wird),
                title: Text(label),
                onTap: () => Navigator.pop(context, b),
              ),
          ],
        ),
      ),
    );
    if (by == null || !mounted) return;
    final text = widget.text;
    _Passage? p;
    switch (by) {
      case _By.verses:
        final r = await showPassageDialog(
          context,
          widget.riwaya,
          text,
          title: l10n.manualByVerses,
          initial: (
            wirdStore.position(widget.riwaya),
            wirdStore.position(widget.riwaya),
          ),
        );
        if (r != null) {
          p = _Passage(r.$1, r.$2, passageLabel(l10n, text, [r.$1, r.$2]));
        }
      case _By.pages:
        final r = await _rangeDialog(
          l10n.manualByPages,
          l10n.manualFromPage,
          l10n.manualToPage,
          text.pageCount,
          text.allVerses[wirdStore.position(widget.riwaya)].page,
        );
        if (r != null) {
          p = _Passage(
            text.firstIndexOnPage(r.$1),
            text.firstIndexOnPage(r.$2 + 1) - 1,
            r.$1 == r.$2
                ? l10n.manualPageOne(r.$1)
                : l10n.manualPageRange(r.$1, r.$2),
          );
        }
      case _By.juz:
        final div = widget.divisions!;
        final r = await _rangeDialog(
          l10n.manualByJuz,
          l10n.manualFromJuz,
          l10n.manualToJuz,
          30,
          div.juzOf(wirdStore.position(widget.riwaya)),
        );
        if (r != null) {
          p = _Passage(
            div.juzStarts[r.$1 - 1],
            r.$2 == 30 ? text.allVerses.length - 1 : div.juzStarts[r.$2] - 1,
            r.$1 == r.$2
                ? l10n.manualJuzOne(r.$1)
                : l10n.manualJuzRange(r.$1, r.$2),
          );
        }
    }
    if (p != null) setState(() => _passages.add(p!));
  }

  /// Choix d'une plage de numéros (pages ou juz').
  Future<(int, int)?> _rangeDialog(
    String title,
    String fromLabel,
    String toLabel,
    int max,
    int start,
  ) {
    final l10n = AppLocalizations.of(context);
    var from = start.clamp(1, max);
    var to = from;
    Widget picker(int value, int min, ValueChanged<int> onChanged) =>
        DropdownButton<int>(
          value: value,
          isExpanded: true,
          menuMaxHeight: 360,
          items: [
            for (var i = min; i <= max; i++)
              DropdownMenuItem(value: i, child: Text('$i')),
          ],
          onChanged: (v) => onChanged(v ?? value),
        );
    return showDialog<(int, int)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fromLabel),
              picker(
                from,
                1,
                (v) => setState(() {
                  from = v;
                  if (to < v) to = v;
                }),
              ),
              const SizedBox(height: 12),
              Text(toLabel),
              picker(to, from, (v) => setState(() => to = v)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (from, to)),
              child: Text(l10n.ok),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_passages.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.manualEmpty)));
      return;
    }
    final indexes = _indexes;
    final dup = wirdStore.alreadyCounted(widget.riwaya, _date, indexes);
    if (dup > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.info_outline),
          content: Text(l10n.manualDuplicate(dup)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.manualSaveAnyway),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    // La position du wird passe à la fin du dernier passage saisi.
    final others = indexes.difference({
      for (var i = _passages.last.first; i <= _passages.last.last; i++) i,
    });
    if (others.isNotEmpty) {
      await wirdStore.recordRead(
        widget.riwaya,
        widget.text,
        others,
        advance: false,
        on: _date,
      );
    }
    await wirdStore.recordRead(widget.riwaya, widget.text, [
      for (var i = _passages.last.first; i <= _passages.last.last; i++) i,
    ], on: _date);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.wirdSaved)));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wirdManual)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.manualHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.manualDate, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var n = 0; n <= 7; n++)
                ChoiceChip(
                  label: Text(_dayLabel(l10n, n)),
                  selected: n == _daysAgo,
                  selectedColor: SectionColors.wird.withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _daysAgo = n),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(l10n.manualPassages, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final p in _passages)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.bookmark_added_outlined,
                  color: SectionColors.wird,
                ),
                title: Text(p.label),
                subtitle: Text(l10n.versesCount(p.last - p.first + 1)),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.cancel,
                  onPressed: () => setState(() => _passages.remove(p)),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(l10n.manualAddPassage),
              onPressed: _add,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.manualCount(_indexes.length),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SectionColors.wird,
                  foregroundColor: Colors.white,
                ),
                onPressed: _save,
                child: Text(l10n.knownSave),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
