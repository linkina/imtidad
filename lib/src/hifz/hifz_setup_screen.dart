import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../reader/go_to_sheet.dart';
import 'hifz_store.dart';
import 'known_picker.dart';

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
  Set<int> _known = {};
  late int _newPerDay = hifzStore.newPerDay;
  late int _reviewPages = hifzStore.reviewPages;
  late HifzOrder _order = hifzStore.order;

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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(l10n.knownHint),
                ),
                const Divider(height: 1),
                Expanded(
                  child: KnownPicker(
                    riwaya: widget.riwaya,
                    text: text,
                    selected: _known,
                    onChanged: (k) => setState(() => _known = k),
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
  if (a.sura != b.sura) {
    return l10n.hifzPassageSpan(
      suraName(a.sura),
      a.number,
      suraName(b.sura),
      b.number,
    );
  }
  return a.number == b.number
      ? l10n.hifzPassageOne(suraName(a.sura), a.sura, a.number)
      : l10n.hifzPassage(suraName(a.sura), a.sura, a.number, b.number);
}

/// Choix d'un passage (du verset… au verset…), en index globaux. Avec
/// [within], seulement les versets de ce morceau de sourate.
Future<(int, int)?> showPassageDialog(
  BuildContext context,
  Riwaya riwaya,
  QuranText text, {
  String? title,
  (int, int)? initial,
  (int, int)? within,
}) {
  final l10n = AppLocalizations.of(context);
  var passage =
      within ?? initial ?? (text.indexOf(114, 1), text.allVerses.length - 1);
  return showDialog<(int, int)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => PopupDialog(
        icon: Icons.menu_book_outlined,
        color: SectionColors.hifz,
        title: Text(title ?? l10n.hifzAddPassage),
        content: within == null
            ? PassagePicker(
                riwaya: riwaya,
                text: text,
                passage: passage,
                onChanged: (p) => setState(() => passage = p),
              )
            : VerseRangePicker(
                text: text,
                first: within.$1,
                last: within.$2,
                passage: passage,
                onChanged: (p) => setState(() => passage = p),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, passage),
            child: Text(l10n.ok),
          ),
        ],
      ),
    ),
  );
}
