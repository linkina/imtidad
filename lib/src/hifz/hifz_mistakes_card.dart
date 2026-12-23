import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/compact_ui.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../audio/listen_sheet.dart';
import '../audio/tasmi3_screen.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import 'hifz_store.dart';
import 'hifz_tab.dart';

/// En haut de l'Accueil : les versets ratés un jour précédent, jusqu'à ce
/// qu'ils soient corrigés. Une seule ligne avec leur nombre ; un toucher la
/// déplie. Rien ne s'affiche sans erreur à revoir.
class HifzMistakesCard extends StatefulWidget {
  const HifzMistakesCard({super.key});

  /// Versets montrés sur la carte ; les autres sont dans le journal.
  static const shown = 3;

  @override
  State<HifzMistakesCard> createState() => _HifzMistakesCardState();
}

class _HifzMistakesCardState extends State<HifzMistakesCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hifzStore, appSettings]),
    builder: (context, _) {
      final riwaya = appSettings.riwaya;
      final errors = hifzStore.errorsToReview(riwaya);
      if (errors.isEmpty) return const SizedBox.shrink();
      return FutureBuilder(
        key: ValueKey(riwaya),
        future: quranRepository.load(riwaya),
        builder: (context, snapshot) {
          final text = snapshot.data;
          if (text == null) return const SizedBox.shrink();
          return _card(context, riwaya, text, errors);
        },
      );
    },
  );

  Widget _card(
    BuildContext context,
    Riwaya riwaya,
    QuranText text,
    List<HifzError> errors,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const TintedIcon(
                      Icons.replay,
                      SectionColors.siyam,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.hifzMistakesTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${errors.length}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: SectionColors.siyam,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _open ? Icons.expand_less : Icons.expand_more,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (_open) ..._verses(l10n, theme, riwaya, text, errors),
          ],
        ),
      ),
    );
  }

  List<Widget> _verses(
    AppLocalizations l10n,
    ThemeData theme,
    Riwaya riwaya,
    QuranText text,
    List<HifzError> errors,
  ) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Text(l10n.hifzMistakesHint, style: theme.textTheme.bodySmall),
    ),
    for (final e in errors.take(HifzMistakesCard.shown)) ...[
      const Divider(height: 1),
      InkWell(
        onTap: () => showMistakeSheet(context, riwaya, text, e.index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _reference(l10n, text, e.index),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              // Un long verset est coupé ici ; un toucher le montre
              // en entier.
              _VerseText(riwaya, text, [e.index], maxLines: 1),
            ],
          ),
        ),
      ),
    ],
    if (errors.length > HifzMistakesCard.shown) ...[
      const Divider(height: 1),
      TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HifzErrorsScreen(riwaya: riwaya, text: text),
          ),
        ),
        child: Text(l10n.hifzMistakesAll(errors.length)),
      ),
    ],
  ];
}

String _reference(AppLocalizations l10n, QuranText text, int index) {
  final v = text.allVerses[index];
  return l10n.verseRef(suraName(v.sura), v.sura, v.number);
}

/// Versets [indexes] à la suite ; [marked] est mis en couleur parmi eux.
class _VerseText extends StatelessWidget {
  const _VerseText(
    this.riwaya,
    this.text,
    this.indexes, {
    this.maxLines,
    this.marked,
  });

  final Riwaya riwaya;
  final QuranText text;
  final List<int> indexes;
  final int? maxLines;
  final int? marked;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        for (final i in indexes)
          TextSpan(
            text:
                '${i == indexes.first ? '' : ' '}'
                '${text.allVerses[i].text}${text.allVerses[i].endMarker}',
            style: i == marked
                ? TextStyle(
                    backgroundColor: tint(
                      SectionColors.siyam,
                      Theme.of(context).brightness,
                    ),
                  )
                : null,
          ),
      ],
    ),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.start,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: riwaya.fontFamily,
      fontSize: 22 * appSettings.quranScale,
      height: 1.9,
    ),
  );
}

/// Versets révisés avec le verset raté.
enum MistakeRange { verse, around, page }

/// Versets à réviser avec [index] : lui seul, avec les deux versets avant et
/// après, ou avec sa page. On reste dans sa sourate.
List<int> mistakeRange(QuranText text, int index, MistakeRange range) {
  final v = text.allVerses[index];
  final (from, to) = switch (range) {
    MistakeRange.verse => (index, index),
    MistakeRange.around => (index - 2, index + 2),
    MistakeRange.page => (
      text.firstIndexOnPage(v.page),
      text.firstIndexOnPage(v.page) + text.versesOnPage(v.page).length - 1,
    ),
  };
  return [
    for (var i = from < 0 ? 0 : from; i <= to; i++)
      if (i < text.allVerses.length && text.allVerses[i].sura == v.sura) i,
  ];
}

/// Un verset à corriger, en entier, seul ou avec les versets autour :
/// l'écouter, le réciter, ou dire qu'il est maîtrisé.
Future<void> showMistakeSheet(
  BuildContext context,
  Riwaya riwaya,
  QuranText text,
  int index,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _MistakeSheet(riwaya: riwaya, text: text, index: index),
);

class _MistakeSheet extends StatefulWidget {
  const _MistakeSheet({
    required this.riwaya,
    required this.text,
    required this.index,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int index;

  @override
  State<_MistakeSheet> createState() => _MistakeSheetState();
}

class _MistakeSheetState extends State<_MistakeSheet> {
  MistakeRange _range = MistakeRange.around;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final indexes = mistakeRange(widget.text, widget.index, _range);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _reference(l10n, widget.text, widget.index),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SegmentedButton<MistakeRange>(
              showSelectedIcon: false,
              segments: [
                for (final (r, label) in [
                  (MistakeRange.verse, l10n.hifzMistakesAlone),
                  (MistakeRange.around, l10n.hifzMistakesAround),
                  (MistakeRange.page, l10n.hifzMistakesPage),
                ])
                  ButtonSegment(
                    value: r,
                    label: Text(label, textAlign: TextAlign.center),
                  ),
              ],
              selected: {_range},
              onSelectionChanged: (s) => setState(() => _range = s.first),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: _VerseText(
                  widget.riwaya,
                  widget.text,
                  indexes,
                  marked: indexes.length > 1 ? widget.index : null,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.headphones),
                    label: Text(l10n.hifzMistakesListen),
                    onPressed: () => showListenSheet(
                      context,
                      riwaya: widget.riwaya,
                      text: widget.text,
                      start: indexes.first,
                      end: indexes.last,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: SectionColors.hifz,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.mic_none),
                    label: Text(l10n.hifzTasmi3Card),
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => Tasmi3Screen(
                          riwaya: widget.riwaya,
                          text: widget.text,
                          indexes: indexes,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            TextButton.icon(
              icon: const Icon(Icons.check),
              label: Text(l10n.hifzMistakesDone),
              onPressed: () async {
                Navigator.pop(context);
                await hifzStore.resolveErrors(widget.riwaya, [widget.index]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
