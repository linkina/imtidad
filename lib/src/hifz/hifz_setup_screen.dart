import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../reader/go_to_sheet.dart';
import 'hifz_store.dart';

/// Premier lancement du hifz : ce qui est déjà mémorisé, puis le rythme.
class HifzSetupScreen extends StatefulWidget {
  const HifzSetupScreen({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  State<HifzSetupScreen> createState() => _HifzSetupScreenState();
}

class _HifzSetupScreenState extends State<HifzSetupScreen> {
  int _step = 0;
  final _suras = <int>{};
  final _passages = <(int, int)>[];
  late int _newPerDay = hifzStore.newPerDay;
  late int _reviewPages = hifzStore.reviewPages;
  late HifzOrder _order = hifzStore.order;

  Set<int> get _known {
    final text = widget.text;
    return {
      for (final s in _suras)
        for (var k = 0; k < text.suras[s - 1].verses.length; k++)
          text.indexOf(s, 1) + k,
      for (final (a, b) in _passages)
        for (var i = a; i <= b; i++) i,
    };
  }

  Future<void> _addPassage() async {
    final r = await showPassageDialog(context, widget.riwaya, widget.text);
    if (r != null) setState(() => _passages.add(r));
  }

  Future<void> _finish() async {
    await hifzStore.setRhythm(
      newPerDay: _newPerDay,
      reviewPages: _reviewPages,
      order: _order,
    );
    await hifzStore.completeSetup(widget.riwaya, widget.text, _known);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = widget.text;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.hifzSetupTitle)),
      body: _step == 0
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(l10n.hifzKnownHint),
                ),
                for (final (a, b) in _passages)
                  ListTile(
                    leading: const Icon(Icons.bookmark_added_outlined),
                    title: Text(passageLabel(l10n, text, [a, b])),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _passages.remove((a, b))),
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: Text(l10n.hifzAddPassage),
                  onPressed: _addPassage,
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: 114,
                    itemBuilder: (context, k) {
                      // Les dernières sourates d'abord : on les connaît
                      // souvent déjà.
                      final s = 114 - k;
                      return CheckboxListTile(
                        value: _suras.contains(s),
                        activeColor: SectionColors.hifz,
                        secondary: CircleAvatar(
                          backgroundColor: SectionColors.hifz.withValues(
                            alpha: 0.15,
                          ),
                          child: Text('$s'),
                        ),
                        title: Text(suraName(s)),
                        subtitle: Text(
                          l10n.versesCount(text.suras[s - 1].verses.length),
                        ),
                        onChanged: (v) => setState(
                          () => v! ? _suras.add(s) : _suras.remove(s),
                        ),
                      );
                    },
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.hifzRhythmTitle, style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                Text(l10n.hifzNewPerDay(_newPerDay)),
                Slider(
                  value: _newPerDay.toDouble(),
                  min: 1,
                  max: 20,
                  divisions: 19,
                  activeColor: SectionColors.hifz,
                  label: '$_newPerDay',
                  onChanged: (v) => setState(() => _newPerDay = v.round()),
                ),
                Text(l10n.hifzReviewPages(_reviewPages)),
                Slider(
                  value: _reviewPages.toDouble(),
                  min: 1,
                  max: 20,
                  divisions: 19,
                  activeColor: SectionColors.hifz,
                  label: '$_reviewPages',
                  onChanged: (v) => setState(() => _reviewPages = v.round()),
                ),
                const SizedBox(height: 8),
                Text(l10n.hifzOrderTitle),
                const SizedBox(height: 8),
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
                  selected: {_order},
                  onSelectionChanged: (s) => setState(() => _order = s.first),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_step == 0)
                Expanded(
                  child: Text(
                    l10n.hifzKnownCount(_known.length),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              if (_step == 1)
                TextButton(
                  onPressed: () => setState(() => _step = 0),
                  child: Text(l10n.onbBack),
                ),
              if (_step == 1) const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SectionColors.hifz,
                  foregroundColor: Colors.white,
                ),
                onPressed: _step == 0
                    ? () => setState(() => _step = 1)
                    : _finish,
                child: Text(_step == 0 ? l10n.onbNext : l10n.hifzFinish),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// « Nom (numéro) · versets a–b » pour un passage [first, last].
String passageLabel(AppLocalizations l10n, QuranText text, List<int> p) {
  final a = text.allVerses[p.first], b = text.allVerses[p.last];
  return a.number == b.number && a.sura == b.sura
      ? l10n.hifzPassageOne(suraName(a.sura), a.sura, a.number)
      : l10n.hifzPassage(suraName(a.sura), a.sura, a.number, b.number);
}

/// Choix d'un passage (du verset… au verset…), en index globaux.
Future<(int, int)?> showPassageDialog(
  BuildContext context,
  Riwaya riwaya,
  QuranText text, {
  String? title,
}) {
  final l10n = AppLocalizations.of(context);
  var from = (114, 1);
  var to = (114, text.suras[113].verses.length);
  return showDialog<(int, int)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title ?? l10n.hifzAddPassage),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.hifzFromVerse),
            VersePicker(
              riwaya: riwaya,
              text: text,
              sura: from.$1,
              verse: from.$2,
              onChanged: (s, v) => setState(() {
                from = (s, v);
                if (to.$1 < s || (to.$1 == s && to.$2 < v)) {
                  to = (s, text.suras[s - 1].verses.length);
                }
              }),
            ),
            const SizedBox(height: 12),
            Text(l10n.hifzToVerse),
            VersePicker(
              riwaya: riwaya,
              text: text,
              sura: to.$1,
              verse: to.$2,
              onChanged: (s, v) => setState(() => to = (s, v)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final a = text.indexOf(from.$1, from.$2);
              final b = text.indexOf(to.$1, to.$2);
              Navigator.pop(context, a <= b ? (a, b) : (b, a));
            },
            child: Text(l10n.ok),
          ),
        ],
      ),
    ),
  );
}
