import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/listen_sheet.dart';
import '../audio/recitation_player.dart';
import '../audio/tasmi3_screen.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'hifz_store.dart';
import 'learn_screen.dart';

/// Ce que l'on fait dans une séance de hifz.
enum HifzSessionKind { learn, review }

/// Mots masqués en mode mémorisation.
enum HideLevel { none, end, all }

/// Séance de hifz verset par verset : apprendre une nouvelle portion ou
/// réviser un passage. Le texte officiel est affiché tel quel ; le mode
/// mémorisation se contente de rendre des mots invisibles.
class HifzSessionScreen extends StatefulWidget {
  const HifzSessionScreen({
    super.key,
    required this.riwaya,
    required this.text,
    required this.indexes,
    required this.kind,
  });

  final Riwaya riwaya;
  final QuranText text;
  final List<int> indexes;
  final HifzSessionKind kind;

  @override
  State<HifzSessionScreen> createState() => _HifzSessionScreenState();
}

class _HifzSessionScreenState extends State<HifzSessionScreen> {
  final _controller = PageController();
  int _page = 0;
  HideLevel _hide = HideLevel.none;

  /// Mots dévoilés d'un toucher, par verset.
  final _revealed = <int, Set<int>>{};

  @override
  void initState() {
    super.initState();
    // En révision, on commence textes masqués pour réciter de mémoire.
    if (widget.kind == HifzSessionKind.review) _hide = HideLevel.all;
  }

  @override
  void dispose() {
    RecitationPlayer.instance.stop();
    _controller.dispose();
    super.dispose();
  }

  bool get _last => _page >= widget.indexes.length - 1;

  void _setHide(HideLevel h) => setState(() {
    _hide = h;
    _revealed.clear();
  });

  Future<void> _finish() async {
    final l10n = AppLocalizations.of(context);
    if (widget.kind == HifzSessionKind.learn) {
      final ok = await showModalBottomSheet<bool>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.check_circle,
                  color: SectionColors.hifz,
                ),
                title: Text(l10n.hifzLearned),
                onTap: () => Navigator.pop(context, true),
              ),
              ListTile(
                leading: const Icon(Icons.schedule),
                title: Text(l10n.hifzNotYet),
                onTap: () => Navigator.pop(context, false),
              ),
            ],
          ),
        ),
      );
      if (ok == null) return;
      if (ok) await hifzStore.markLearned(widget.riwaya, widget.indexes);
    } else {
      final grade = await showModalBottomSheet<HifzGrade>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.hifzGradeTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final (g, icon, color, label) in [
                (
                  HifzGrade.good,
                  Icons.sentiment_very_satisfied,
                  StyleColors.accentDark,
                  l10n.hifzGood,
                ),
                (
                  HifzGrade.hesitant,
                  Icons.sentiment_neutral,
                  SectionColors.streak,
                  l10n.hifzHesitant,
                ),
                (
                  HifzGrade.again,
                  Icons.replay,
                  SectionColors.siyam,
                  l10n.hifzAgain,
                ),
              ])
                ListTile(
                  leading: Icon(icon, color: color),
                  title: Text(label),
                  onTap: () => Navigator.pop(context, g),
                ),
            ],
          ),
        ),
      );
      if (grade == null) return;
      await hifzStore.grade(widget.riwaya, widget.text, widget.indexes, grade);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.kind == HifzSessionKind.learn
              ? l10n.hifzLearn
              : l10n.hifzReview,
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.headphones),
            label: Text(l10n.hifzLearn),
            onPressed: () async {
              await RecitationPlayer.instance.stop();
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LearnScreen(
                    riwaya: widget.riwaya,
                    text: widget.text,
                    indexes: widget.indexes,
                  ),
                ),
              );
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.mic_none),
            label: Text(l10n.hifzTasmi3Card),
            onPressed: () async {
              await RecitationPlayer.instance.stop();
              if (!context.mounted) return;
              final done = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => Tasmi3Screen(
                    riwaya: widget.riwaya,
                    text: widget.text,
                    indexes: widget.indexes,
                  ),
                ),
              );
              if (done == true && context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<HideLevel>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: HideLevel.none,
                  label: Text(l10n.hifzHideNone, softWrap: false),
                ),
                ButtonSegment(
                  value: HideLevel.end,
                  label: Text(l10n.hifzHideEnd, softWrap: false),
                ),
                ButtonSegment(
                  value: HideLevel.all,
                  label: Text(l10n.hifzHideAll, softWrap: false),
                ),
              ],
              selected: {_hide},
              onSelectionChanged: (s) => _setHide(s.first),
            ),
          ),
          if (_hide != HideLevel.none)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.hifzTapToReveal,
                style: theme.textTheme.bodySmall,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${_page + 1} / ${widget.indexes.length}',
              style: theme.textTheme.labelLarge,
            ),
          ),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.indexes.length,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (context, p) {
                  final i = widget.indexes[p];
                  return HifzVerseCard(
                    riwaya: widget.riwaya,
                    text: widget.text,
                    index: i,
                    hide: _hide,
                    revealed: _revealed[i] ?? const {},
                    onReveal: (w) =>
                        setState(() => (_revealed[i] ??= {}).add(w)),
                  );
                },
              ),
            ),
          ),
          RecitationBar(text: widget.text),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              l10n.hifzHelpNote,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              // Comme dans un mushaf : suivant à gauche, précédent à droite.
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: _page > 0
                          ? () => _controller.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            )
                          : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 52),
                      ),
                      child: const Icon(Icons.east),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _finish,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          backgroundColor: SectionColors.hifz,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(l10n.hifzFinish),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: _last
                          ? null
                          : () => _controller.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 52),
                        backgroundColor: SectionColors.hifz,
                        foregroundColor: Colors.white,
                      ),
                      child: const Icon(Icons.west),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HifzVerseCard extends StatelessWidget {
  const HifzVerseCard({
    super.key,
    required this.riwaya,
    required this.text,
    required this.index,
    required this.hide,
    required this.revealed,
    required this.onReveal,
    this.footer,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int index;
  final HideLevel hide;
  final Set<int> revealed;
  final void Function(int word) onReveal;

  /// Boutons sous le verset.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = text.allVerses[index];
    final sura = text.suras[v.sura - 1];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
          child: Column(
            children: [
              Text(
                sura.headers.isNotEmpty ? sura.headers.first : '${sura.number}',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
              ),
              Text(
                l10n.verseOf(v.number, sura.verses.length),
                style: theme.textTheme.bodySmall,
              ),
              const Divider(),
              const SizedBox(height: 8),
              if (v.number == 1)
                for (final header in sura.headers.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      header,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: riwaya.fontFamily,
                        fontSize: 24 * appSettings.quranScale,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
              MaskedVerse(
                verse: v,
                riwaya: riwaya,
                hide: hide,
                revealed: revealed,
                onReveal: onReveal,
              ),
              if (footer case final footer?) ...[
                const SizedBox(height: 16),
                footer,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Verset officiel dont certains mots sont rendus invisibles (même place,
/// fond grisé). Les mots sont les portions du texte entre deux espaces.
class MaskedVerse extends StatelessWidget {
  const MaskedVerse({
    super.key,
    required this.verse,
    required this.riwaya,
    required this.hide,
    required this.revealed,
    required this.onReveal,
  });

  final Verse verse;
  final Riwaya riwaya;
  final HideLevel hide;
  final Set<int> revealed;
  final void Function(int word) onReveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = verse.text.split(' ');
    final firstHidden = switch (hide) {
      HideLevel.none => words.length,
      HideLevel.end => (words.length + 1) ~/ 2,
      HideLevel.all => 0,
    };
    final style = TextStyle(
      fontFamily: riwaya.fontFamily,
      fontSize: 28 * appSettings.quranScale,
      height: 2,
      color: theme.colorScheme.onSurface,
    );
    final mask = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (var w = 0; w < words.length; w++) ...[
            if (w > 0) const TextSpan(text: ' '),
            if (w < firstHidden || revealed.contains(w) || words[w].isEmpty)
              TextSpan(text: words[w])
            else
              TextSpan(
                text: words[w],
                style: style.copyWith(
                  color: Colors.transparent,
                  backgroundColor: mask,
                ),
                recognizer: TapGestureRecognizer()..onTap = () => onReveal(w),
              ),
          ],
          TextSpan(text: verse.endMarker),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }
}
