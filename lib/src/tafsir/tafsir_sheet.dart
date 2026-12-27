import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../reader/load_error_view.dart';
import 'tafsir_repository.dart';

/// Tafsir du verset [index], avec passage au verset précédent ou suivant.
/// Avec [hideVerse], le verset reste caché jusqu'à ce qu'on le demande (il
/// est en train d'être appris).
Future<void> showTafsirSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  required int index,
  bool hideVerse = false,
}) => _showTall(
  context,
  AppLocalizations.of(context).tafsirTitle,
  (controller) => TafsirView(
    riwaya: riwaya,
    text: text,
    index: index,
    hideVerse: hideVerse,
    controller: controller,
  ),
);

/// أسباب النزول du verset [verse], ou de toute la sourate sans [verse].
Future<void> showNuzulSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required int sura,
  int? verse,
}) => _showTall(
  context,
  '${AppLocalizations.of(context).nuzulTitle} · ${suraName(sura)}',
  (controller) => NuzulView(
    riwaya: riwaya,
    sura: sura,
    verse: verse,
    controller: controller,
  ),
);

Future<void> _showTall(
  BuildContext context,
  String title,
  Widget Function(ScrollController controller) builder,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  elevation: 0,
  // La feuille s'étire avec le défilement : le cadre est à l'intérieur.
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.8,
    maxChildSize: 1,
    builder: (context, controller) =>
        PopupFrame(title: Text(title), sheet: true, body: builder(controller)),
  ),
);

/// Remet le sens de lecture de la langue de l'app (les lecteurs défilent de
/// droite à gauche).
TextDirection _directionOf(String language) =>
    language == 'ar' ? TextDirection.rtl : TextDirection.ltr;

class TafsirView extends StatefulWidget {
  const TafsirView({
    super.key,
    required this.riwaya,
    required this.text,
    required this.index,
    this.hideVerse = false,
    this.controller,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int index;
  final bool hideVerse;
  final ScrollController? controller;

  @override
  State<TafsirView> createState() => _TafsirViewState();
}

class _TafsirViewState extends State<TafsirView> {
  late int _index = widget.index;
  late bool _hidden = widget.hideVerse;

  void _go(int index) {
    setState(() {
      _index = index;
      _hidden = widget.hideVerse;
    });
    final c = widget.controller;
    if (c != null && c.hasClients) c.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.tafsir, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = widget.text.allVerses[_index];
    final verses = hafsVerses(widget.riwaya, v.sura, v.number);
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final edition =
            appSettings.tafsirEdition ??
            TafsirEdition.forLanguage(
              Localizations.localeOf(context).languageCode,
            );
        return ListView(
          controller: widget.controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: l10n.tafsirPrevious,
                  onPressed: _index > 0 ? () => _go(_index - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    l10n.verseRef(suraName(v.sura), v.sura, v.number),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.tafsirNext,
                  onPressed: _index < widget.text.allVerses.length - 1
                      ? () => _go(_index + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_hidden)
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _hidden = false),
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text(l10n.tafsirShowVerse),
                ),
              )
            else
              Text(
                '${v.text}${v.endMarker}',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: widget.riwaya.fontFamily,
                  fontSize: 22 * appSettings.quranScale,
                  height: 1.9,
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final e in TafsirEdition.values)
                  ChoiceChip(
                    label: Text(e.label),
                    selected: e == edition,
                    onSelected: (_) => appSettings.setTafsirEdition(e),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder(
              key: ValueKey(edition),
              future: tafsirRepository.load(edition),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return LoadErrorView(
                    error: snapshot.error,
                    onRetry: () => setState(() {}),
                  );
                }
                final data = snapshot.data;
                if (data == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text(l10n.loading)),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final n in verses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _SourceText(
                          data[v.sura - 1][n - 1],
                          language: edition.language,
                        ),
                      ),
                  ],
                );
              },
            ),
            const Divider(),
            Text(switch (edition) {
              TafsirEdition.mukhtasarAr => l10n.tafsirSourceMukhtasarAr,
              TafsirEdition.muyassarAr => l10n.tafsirSourceMuyassar,
              TafsirEdition.mukhtasarFr => l10n.tafsirSourceMukhtasarFr,
              TafsirEdition.mukhtasarEn => l10n.tafsirSourceMukhtasarEn,
            }, style: theme.textTheme.bodySmall),
            if (widget.riwaya == Riwaya.warsh) const _HafsNotice(),
          ],
        );
      },
    );
  }
}

class NuzulView extends StatelessWidget {
  const NuzulView({
    super.key,
    required this.riwaya,
    required this.sura,
    this.verse,
    this.controller,
  });

  final Riwaya riwaya;
  final int sura;
  final int? verse;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.tafsir, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final nuzul = tafsirRepository.nuzulOrNull;
    final narrations = nuzul == null
        ? const <NuzulNarration>[]
        : verse == null
        ? nuzul.ofSura(sura)
        : nuzul.ofVerse(riwaya, sura, verse!);
    String? shown;
    final children = <Widget>[];
    for (final n in narrations) {
      final (first, last) = riwayaVerses(riwaya, sura, n.first, n.last);
      final label = first == last
          ? l10n.nuzulVerse(first)
          : l10n.nuzulVerses(first, last);
      if (label != shown) {
        shown = label;
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: ImtidadColors.gold,
              ),
            ),
          ),
        );
      }
      children.add(_NarrationCard(n));
    }
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(
          l10n.nuzulIntro,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        ...children,
        const SizedBox(height: 12),
        Text(l10n.nuzulSource, style: theme.textTheme.bodySmall),
        if (riwaya == Riwaya.warsh) const _HafsNotice(),
      ],
    );
  }
}

class _NarrationCard extends StatelessWidget {
  const _NarrationCard(this.narration);

  final NuzulNarration narration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SourceText(narration.text, language: 'ar'),
            const Divider(height: 24),
            for (final g in narration.grading)
              Text(
                g,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 14 * appSettings.quranScale,
                  height: 1.6,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Texte d'une source, sans changer un mot. Seuls les chiffres sont affichés
/// en 0-9, comme dans toute l'app (choix de Sarah) ; le fichier reste intact.
class _SourceText extends StatelessWidget {
  const _SourceText(this.text, {required this.language});

  final String text;
  final String language;

  @override
  Widget build(BuildContext context) => SelectableText(
    latinDigits(text),
    textDirection: _directionOf(language),
    textAlign: TextAlign.start,
    style: language == 'ar'
        ? TextStyle(
            fontFamily: 'Amiri',
            fontSize: 19 * appSettings.quranScale,
            height: 1.8,
          )
        : TextStyle(fontSize: 16 * appSettings.quranScale, height: 1.5),
  );
}

class _HafsNotice extends StatelessWidget {
  const _HafsNotice();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18, color: ImtidadColors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            AppLocalizations.of(context).tafsirHafsNotice,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}

/// Bouton en haut d'une sourate qui a des récits de سبب نزول.
class NuzulSuraButton extends StatelessWidget {
  const NuzulSuraButton({super.key, required this.riwaya, required this.sura});

  final Riwaya riwaya;
  final int sura;

  @override
  Widget build(BuildContext context) {
    final nuzul = tafsirRepository.nuzulOrNull;
    if (nuzul == null || nuzul.ofSura(sura).isEmpty) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => showNuzulSheet(context, riwaya: riwaya, sura: sura),
      icon: const Icon(Icons.history_edu, size: 18),
      label: Text(AppLocalizations.of(context).nuzulTitle),
    );
  }
}
