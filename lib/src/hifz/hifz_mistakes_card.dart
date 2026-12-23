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
/// qu'ils soient corrigés. Rien ne s'affiche sans erreur à revoir.
class HifzMistakesCard extends StatelessWidget {
  const HifzMistakesCard({super.key});

  /// Versets montrés sur la carte ; les autres sont dans le journal.
  static const shown = 3;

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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  const TintedIcon(Icons.replay, SectionColors.siyam, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.hifzMistakesTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          l10n.hifzMistakesHint,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            for (final e in errors.take(shown)) ...[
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
                      _VerseText(riwaya, text.allVerses[e.index], maxLines: 2),
                    ],
                  ),
                ),
              ),
            ],
            if (errors.length > shown) ...[
              const Divider(height: 1),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        HifzErrorsScreen(riwaya: riwaya, text: text),
                  ),
                ),
                child: Text(l10n.hifzMistakesAll(errors.length)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _reference(AppLocalizations l10n, QuranText text, int index) {
  final v = text.allVerses[index];
  return l10n.verseRef(suraName(v.sura), v.sura, v.number);
}

class _VerseText extends StatelessWidget {
  const _VerseText(this.riwaya, this.verse, {this.maxLines});

  final Riwaya riwaya;
  final Verse verse;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Text(
    '${verse.text}${verse.endMarker}',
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

/// Un verset à corriger, en entier : l'écouter, le réciter, ou dire qu'il
/// est maîtrisé.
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
  builder: (sheet) {
    final l10n = AppLocalizations.of(sheet);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _reference(l10n, text, index),
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: _VerseText(riwaya, text.allVerses[index]),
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
                      sheet,
                      riwaya: riwaya,
                      text: text,
                      start: index,
                      end: index,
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
                    onPressed: () => Navigator.of(sheet).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => Tasmi3Screen(
                          riwaya: riwaya,
                          text: text,
                          indexes: [index],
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
                Navigator.pop(sheet);
                await hifzStore.resolveErrors(riwaya, [index]);
              },
            ),
          ],
        ),
      ),
    );
  },
);
