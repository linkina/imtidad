import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/similar_verses.dart';
import '../quran/sura_names.dart';

/// Couleur du texte d'un verset qui a des versets similaires.
Color similarVerseColor(Brightness b) =>
    b == Brightness.dark ? const Color(0xFF8EC5F5) : const Color(0xFF1D5FA8);

/// Couleur du verset [index] dans la lecture, ou null (couleur normale).
Color? similarColorOf(BuildContext context, Riwaya riwaya, int index) =>
    appSettings.colorSimilar && hasSimilarVerses(riwaya, index)
    ? similarVerseColor(Theme.of(context).brightness)
    : null;

/// Versets similaires au verset [index], avec leurs différences marquées.
class SimilarVersesList extends StatefulWidget {
  const SimilarVersesList({
    super.key,
    required this.riwaya,
    required this.text,
    required this.index,
    this.onOpen,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int index;

  /// Ouvre la lecture au verset touché. Null : les passages se lisent ici
  /// seulement.
  final ValueChanged<int>? onOpen;

  @override
  State<SimilarVersesList> createState() => _SimilarVersesListState();
}

class _SimilarVersesListState extends State<SimilarVersesList> {
  static const _short = 3;
  bool _all = false;

  late final _links = similarVerses(widget.riwaya, widget.index);

  String _textOf(VerseRange r, {required bool markers}) => [
    for (final v in widget.text.allVerses.sublist(r.first, r.last + 1))
      markers ? '${v.text}${v.endMarker}' : v.text,
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (_links.isEmpty) return const SizedBox.shrink();
    final shown = _all || _links.length <= _short + 1
        ? _links
        : _links.take(_short).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Text(
            l10n.similarTitle(_links.length),
            style: theme.textTheme.titleMedium?.copyWith(
              color: similarVerseColor(theme.brightness),
            ),
          ),
        ),
        for (final link in shown) _card(context, l10n, link),
        if (shown.length < _links.length)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => _all = true),
              child: Text(l10n.similarShowAll(_links.length)),
            ),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, AppLocalizations l10n, SimilarLink link) {
    final theme = Theme.of(context);
    final v = widget.text.allVerses[link.other.first];
    final onOpen = widget.onOpen;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen == null ? null : () => onOpen(link.other.first),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.verseRef(suraName(v.sura), v.sura, v.number),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (onOpen != null)
                    Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(children: _spans(theme, link)),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: widget.riwaya.fontFamily,
                  fontSize: 21 * appSettings.quranScale,
                  height: 1.9,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Le texte officiel tel quel, coupé seulement aux espaces.
  List<InlineSpan> _spans(ThemeData theme, SimilarLink link) {
    final kinds = compareWords(
      _textOf(link.own, markers: false),
      _textOf(link.other, markers: false),
    );
    final different = TextStyle(
      backgroundColor: const Color(0xFFF97316)
          .withValues(alpha: theme.brightness == Brightness.dark ? 0.38 : 0.25),
    );
    final outside = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final spans = <InlineSpan>[];
    var k = 0;
    for (var i = link.other.first; i <= link.other.last; i++) {
      final v = widget.text.allVerses[i];
      final words = v.text.split(' ');
      for (var w = 0; w < words.length; w++) {
        final kind = kinds[k++];
        // L'espace prend la marque seulement entre deux mots marqués.
        final joined = w + 1 < words.length && kinds[k] == kind;
        final style = switch (kind) {
          WordMatch.same => null,
          WordMatch.different => different,
          WordMatch.outside => outside,
        };
        spans.add(TextSpan(text: words[w], style: style));
        if (w + 1 < words.length) {
          spans.add(TextSpan(text: ' ', style: joined ? style : null));
        }
      }
      spans.add(
        TextSpan(text: i < link.other.last ? '${v.endMarker} ' : v.endMarker),
      );
    }
    return spans;
  }
}
