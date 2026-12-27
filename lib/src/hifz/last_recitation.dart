import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/compact_ui.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/settings.dart';
import '../app/theme.dart';
import '../audio/tasmi3_screen.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import 'hifz_setup_screen.dart' show passageLabel;
import 'hifz_store.dart';
import 'hifz_tab.dart' show HifzErrorsScreen;
import 'mistake_sheet.dart';

/// Versets de [x] où un mot a été raté ou aidé.
Set<int> missedVerses(HifzRecitation x, QuranText text) {
  final out = <int>{};
  var w = 0;
  for (var i = x.first; i <= x.last; i++) {
    final end = w + text.allVerses[i].text.split(' ').length;
    for (; w < end; w++) {
      if (x.wrong.contains(w) || x.helped.contains(w)) out.add(i);
    }
  }
  return out;
}

/// Versets ratés dans les récitations [day], pas encore corrigés.
Set<int> _toFix(Riwaya r, QuranText text, List<HifzRecitation> day) => {
  for (final x in day)
    for (final i in missedVerses(x, text))
      if (hifzStore.hasError(r, i)) i,
};

String _continueLabel(
  AppLocalizations l10n,
  QuranText text,
  HifzRecitation last,
  int next,
) {
  final v = text.allVerses[next];
  return v.sura == text.allVerses[last.last].sura
      ? l10n.lastRecContinue(v.number)
      : l10n.lastRecContinueSura(suraName(v.sura));
}

Future<void> _recite(
  BuildContext context,
  Riwaya riwaya,
  QuranText text,
  List<int> indexes,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => Tasmi3Screen(riwaya: riwaya, text: text, indexes: indexes),
  ),
);

/// En haut de l'Accueil : la dernière récitation, sur une ligne qui se
/// déplie pour la continuer ou la revoir. Les erreurs des jours passés qui
/// n'en font pas partie restent dans le journal, avec un lien.
class LastRecitationCard extends StatefulWidget {
  const LastRecitationCard({super.key});

  @override
  State<LastRecitationCard> createState() => _LastRecitationCardState();
}

class _LastRecitationCardState extends State<LastRecitationCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hifzStore, appSettings]),
    builder: (context, _) {
      final riwaya = appSettings.riwaya;
      if (hifzStore.lastRecitations(riwaya).isEmpty &&
          hifzStore.errorsToReview(riwaya).isEmpty) {
        return const SizedBox.shrink();
      }
      return FutureBuilder(
        key: ValueKey(riwaya),
        future: quranRepository.load(riwaya),
        builder: (context, snapshot) {
          final text = snapshot.data;
          if (text == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _card(context, riwaya, text),
          );
        },
      );
    },
  );

  Widget _card(BuildContext context, Riwaya riwaya, QuranText text) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final day = hifzStore.lastRecitations(riwaya);
    final fix = _toFix(riwaya, text, day);
    final others = [
      for (final e in hifzStore.errorsToReview(riwaya))
        if (!fix.contains(e.index)) e,
    ].length;
    void push(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    void openJournal() => push(HifzErrorsScreen(riwaya: riwaya, text: text));
    if (day.isEmpty) {
      return CompactBanner(
        icon: Icons.replay,
        color: SectionColors.siyam,
        title: l10n.hifzMistakesTitle,
        subtitle: l10n.hifzErrorsCount(others),
        onTap: openJournal,
      );
    }
    final next = hifzStore.continuation(riwaya, text);
    final subtitle = fix.isNotEmpty
        ? l10n.hifzErrorsCount(fix.length)
        : others > 0
        ? l10n.lastRecOthers(others)
        : null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const TintedIcon(
                    Icons.mic_none,
                    SectionColors.hifz,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dayLabel(context, l10n, text, day.last),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (next != null)
                    _ContinueButton(
                      label: _continueLabel(l10n, text, day.last, next.first),
                      onPressed: () => _recite(context, riwaya, text, next),
                    ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(l10n.lastRecView),
                    onPressed: () =>
                        push(LastRecitationScreen(riwaya: riwaya, text: text)),
                  ),
                  if (others > 0)
                    TextButton(
                      onPressed: openJournal,
                      child: Text(l10n.lastRecOthers(others)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _dayLabel(
  BuildContext context,
  AppLocalizations l10n,
  QuranText text,
  HifzRecitation x,
) {
  // La partie récitée seulement, si le tasmi3 a été interrompu.
  final passage = passageLabel(l10n, text, [x.first, x.next - 1]);
  final day = DateTime(x.at.year, x.at.month, x.at.day);
  final today = hifzStore.today;
  if (!day.isBefore(today)) return l10n.lastRecToday(passage);
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return l10n.lastRecYesterday(passage);
  }
  final lang = Localizations.localeOf(context).languageCode;
  return l10n.lastRecOn(
    latinDigits(DateFormat.MMMd(lang).format(day)),
    passage,
  );
}

class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: SectionColors.hifz,
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.play_arrow),
    label: Text(label),
    onPressed: onPressed,
  );
}

/// Tout ce qui a été récité le dernier jour, avec les mots ratés en rouge,
/// comme à la fin du tasmi3. Un verset corrigé depuis redevient vert.
class LastRecitationScreen extends StatelessWidget {
  const LastRecitationScreen({
    super.key,
    required this.riwaya,
    required this.text,
  });

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.tasmi3, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: hifzStore,
      builder: (context, _) {
        final day = hifzStore.lastRecitations(riwaya);
        final next = hifzStore.continuation(riwaya, text);
        return Scaffold(
          appBar: AppBar(title: Text(l10n.lastRecView)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final x in day) ...[
                Text(
                  _dayLabel(context, l10n, text, x),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  x.words == 0 ? l10n.lastRecAudioOnly : l10n.lastRecHint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                _RecitedText(riwaya: riwaya, text: text, recitation: x),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.replay),
                  label: Text(l10n.lastRecRedo),
                  onPressed: () => _recite(context, riwaya, text, [
                    for (var i = x.first; i <= x.last; i++) i,
                  ]),
                ),
                const SizedBox(height: 24),
              ],
            ],
          ),
          bottomNavigationBar: next == null || day.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: _ContinueButton(
                      label: _continueLabel(l10n, text, day.last, next.first),
                      onPressed: () => _recite(context, riwaya, text, next),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// Texte officiel d'une récitation, coloré mot par mot.
class _RecitedText extends StatefulWidget {
  const _RecitedText({
    required this.riwaya,
    required this.text,
    required this.recitation,
  });

  final Riwaya riwaya;
  final QuranText text;
  final HifzRecitation recitation;

  @override
  State<_RecitedText> createState() => _RecitedTextState();
}

class _RecitedTextState extends State<_RecitedText> {
  final _taps = <int, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _tap(int i) =>
      _taps[i] ??= TapGestureRecognizer()
        ..onTap = () =>
            showMistakeSheet(context, widget.riwaya, widget.text, i);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final x = widget.recitation;
    final spans = <InlineSpan>[];
    var w = 0;
    for (var i = x.first; i < x.next; i++) {
      final verse = widget.text.allVerses[i];
      final open = hifzStore.hasError(widget.riwaya, i);
      for (final word in verse.text.split(' ')) {
        final k = w++;
        final color = x.words == 0
            ? null
            : open && x.wrong.contains(k)
            ? theme.colorScheme.error
            : open && x.helped.contains(k)
            ? SectionColors.streak
            : StyleColors.accentDark;
        spans.add(
          TextSpan(
            text: '$word ',
            style: TextStyle(color: color),
            recognizer: _tap(i),
          ),
        );
      }
      spans.add(TextSpan(text: '${verse.endMarker} ', recognizer: _tap(i)));
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: widget.riwaya.fontFamily,
        fontSize: 24 * appSettings.quranScale,
        height: 2,
        color: theme.colorScheme.onSurface,
      ),
    );
  }
}
