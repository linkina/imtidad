import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import 'hifz_setup_screen.dart' show showPassageDialog;
import 'hifz_store.dart';

/// Un morceau de sourate à l'intérieur d'un juz' (index globaux).
typedef _Part = ({int sura, int first, int last});

/// Choix de ce qui est déjà mémorisé : les 30 juz' (le juz' 30 en
/// premier), chacun avec ses sourates. Cocher un juz' coche tous ses
/// versets ; « versets » permet de garder une partie d'une sourate.
class KnownPicker extends StatelessWidget {
  const KnownPicker({
    super.key,
    required this.riwaya,
    required this.text,
    required this.selected,
    required this.onChanged,
  });

  final Riwaya riwaya;
  final QuranText text;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  bool? _state(int first, int last) {
    var n = 0;
    for (var i = first; i <= last; i++) {
      if (selected.contains(i)) n++;
    }
    return n == 0 ? false : (n == last - first + 1 ? true : null);
  }

  void _set(int first, int last, bool on) {
    final next = {...selected};
    for (var i = first; i <= last; i++) {
      on ? next.add(i) : next.remove(i);
    }
    onChanged(next);
  }

  List<_Part> _parts(int first, int last) {
    final out = <_Part>[];
    var i = first;
    while (i <= last) {
      final s = text.allVerses[i].sura;
      final suraEnd =
          text.indexOf(s, text.suras[s - 1].verses.first.number) +
          text.suras[s - 1].verses.length -
          1;
      final end = suraEnd < last ? suraEnd : last;
      out.add((sura: s, first: i, last: end));
      i = end + 1;
    }
    return out;
  }

  Future<void> _choose(BuildContext context, _Part p) async {
    final r = await showPassageDialog(
      context,
      riwaya,
      text,
      initial: (p.first, p.last),
    );
    if (r == null) return;
    final next = {...selected};
    for (var i = p.first; i <= p.last; i++) {
      next.remove(i);
    }
    for (var i = r.$1; i <= r.$2; i++) {
      next.add(i);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: QuranDivisions.load(riwaya, text),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final div = snap.data;
        final total = text.allVerses.length;
        final groups = div == null
            ? [(0, 0, total - 1)]
            : [
                for (var j = 29; j >= 0; j--)
                  (
                    j + 1,
                    div.juzStarts[j],
                    j == 29 ? total - 1 : div.juzStarts[j + 1] - 1,
                  ),
              ];
        return ListView.builder(
          itemCount: groups.length,
          itemBuilder: (context, g) {
            final (juz, first, last) = groups[g];
            final parts = _parts(first, last);
            final tiles = [
              for (final p in parts.reversed) _partTile(context, p),
            ];
            if (juz == 0) return Column(children: tiles);
            final l10n = AppLocalizations.of(context);
            return ExpansionTile(
              leading: Checkbox(
                tristate: true,
                value: _state(first, last),
                activeColor: SectionColors.hifz,
                onChanged: (_) =>
                    _set(first, last, _state(first, last) != true),
              ),
              title: Text(l10n.juzLabel(juz)),
              subtitle: Text(
                parts.length == 1
                    ? suraName(parts.first.sura)
                    : '${suraName(parts.first.sura)} … '
                          '${suraName(parts.last.sura)}',
              ),
              children: tiles,
            );
          },
        );
      },
    );
  }

  Widget _partTile(BuildContext context, _Part p) {
    final l10n = AppLocalizations.of(context);
    final sura = text.suras[p.sura - 1];
    final a = text.allVerses[p.first].number;
    final b = text.allVerses[p.last].number;
    final whole = a == sura.verses.first.number && b == sura.verses.last.number;
    // Plage réellement cochée, si elle est d'un seul tenant.
    final picked = [
      for (var i = p.first; i <= p.last; i++)
        if (selected.contains(i)) i,
    ];
    final state = _state(p.first, p.last);
    final String subtitle;
    if (state == null &&
        picked.isNotEmpty &&
        picked.last - picked.first + 1 == picked.length) {
      subtitle = l10n.knownRange(
        text.allVerses[picked.first].number,
        text.allVerses[picked.last].number,
      );
    } else {
      subtitle = whole
          ? l10n.versesCount(sura.verses.length)
          : l10n.knownRange(a, b);
    }
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 24, end: 8),
      leading: Checkbox(
        tristate: true,
        value: state,
        activeColor: SectionColors.hifz,
        onChanged: (_) => _set(p.first, p.last, state != true),
      ),
      title: Text('${suraName(p.sura)} (${p.sura})'),
      subtitle: Text(subtitle),
      trailing: TextButton(
        onPressed: () => _choose(context, p),
        child: Text(l10n.knownVerses),
      ),
      onTap: () => _set(p.first, p.last, state != true),
    );
  }
}

/// Modifier à tout moment ce qui était su avant l'app.
class KnownPickerScreen extends StatefulWidget {
  const KnownPickerScreen({
    super.key,
    required this.riwaya,
    required this.text,
  });

  final Riwaya riwaya;
  final QuranText text;

  @override
  State<KnownPickerScreen> createState() => _KnownPickerScreenState();
}

class _KnownPickerScreenState extends State<KnownPickerScreen> {
  late final Set<int> _initial = hifzStore.cards(widget.riwaya).keys.toSet();
  late Set<int> _selected = {..._initial};

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final added = _selected.difference(_initial);
    final removed = _initial.difference(_selected);
    if (removed.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l10n.knownRemoveConfirm(removed.length)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.ok),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await hifzStore.forget(widget.riwaya, removed);
    }
    if (added.isNotEmpty) {
      await hifzStore.addKnown(widget.riwaya, widget.text, added);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.knownSaved)));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.knownTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(l10n.knownHint),
          ),
          const Divider(height: 1),
          Expanded(
            child: KnownPicker(
              riwaya: widget.riwaya,
              text: widget.text,
              selected: _selected,
              onChanged: (s) => setState(() => _selected = s),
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
                  l10n.knownCount(_selected.length),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SectionColors.hifz,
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
