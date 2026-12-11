import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../wird/wird_store.dart';
import 'bookmarks.dart';
import 'mushaf_reader_screen.dart';
import 'reading_timer.dart';

/// Ouvre le wird dans l'affichage choisi (page du mushaf ou verset par
/// verset).
Future<void> openWird(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => wirdStore.versePerVerse
        ? VerseReaderScreen(riwaya: appSettings.riwaya)
        : MushafReaderScreen(riwaya: appSettings.riwaya, mode: ReaderMode.wird),
  ),
);

/// Wird verset par verset : un verset officiel par écran, « Suivant »
/// le compte comme lu, « J'ai fini » enregistre la position et montre le
/// bilan de la séance.
class VerseReaderScreen extends StatefulWidget {
  const VerseReaderScreen({super.key, required this.riwaya});

  final Riwaya riwaya;

  @override
  State<VerseReaderScreen> createState() => _VerseReaderScreenState();
}

class _VerseReaderScreenState extends State<VerseReaderScreen> {
  late final Future<(QuranText, QuranDivisions?)> _data = () async {
    final text = await quranRepository.load(widget.riwaya);
    return (text, await QuranDivisions.load(widget.riwaya, text));
  }();

  PageController? _controller;
  int _index = 0;
  final _session = ValueNotifier(Duration.zero);
  final _readThisSession = <int>{};

  @override
  void dispose() {
    _controller?.dispose();
    _session.dispose();
    super.dispose();
  }

  void _init(QuranText text) {
    if (_controller != null) return;
    _index = wirdStore
        .position(widget.riwaya)
        .clamp(0, text.allVerses.length - 1);
    _controller = PageController(initialPage: _index);
  }

  Future<void> _markRead(QuranText text, int index) async {
    _readThisSession.add(index);
    await wirdStore.recordRead(widget.riwaya, text, [index]);
  }

  Future<void> _onPageChanged(QuranText text, int i) async {
    final old = _index;
    setState(() => _index = i);
    // Glisser vers l'avant compte le verset quitté comme lu.
    if (i == old + 1) await _markRead(text, old);
  }

  void _next(QuranText text) {
    if (_index >= text.allVerses.length - 1) {
      _finish(text);
      return;
    }
    _controller?.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _previous() => _controller?.previousPage(
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  Future<void> _finish(QuranText text) async {
    final l10n = AppLocalizations.of(context);
    await _markRead(text, _index);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: ImtidadColors.gold,
          size: 48,
        ),
        title: Text(l10n.sessionDone),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.sessionVerses(_readThisSession.length)),
            Text(l10n.sessionTime(formatSession(_session.value))),
            const SizedBox(height: 8),
            Text(
              l10n.wirdToday(
                formatAmount(wirdStore.todayAmount),
                formatAmount(wirdStore.amount),
                unitLabel(l10n, wirdStore.unit),
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: wirdStore.todayRatio),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text(snapshot.hasError ? l10n.loadError : l10n.loading),
            ),
          );
        }
        final (text, divisions) = snapshot.data!;
        _init(text);
        return _build(context, text, divisions);
      },
    );
  }

  Widget _build(BuildContext context, QuranText text, QuranDivisions? div) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = text.allVerses[_index];
    final sura = text.suras[v.sura - 1];
    // Versets restants jusqu'au prochain hizb (Hafs) ou à la fin de la
    // sourate (Warsh, en attendant les hizb).
    final String remainingLabel;
    if (div != null) {
      final h = div.hizbOf(_index);
      final end = h < 60 ? div.hizbStarts[h] : text.allVerses.length;
      remainingLabel = l10n.versesLeftInHizb(end - _index - 1, h);
    } else {
      remainingLabel = l10n.versesLeftInSura(sura.verses.length - v.number);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabWird),
        actions: [
          ValueListenableBuilder(
            valueListenable: _session,
            builder: (context, d, _) => Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, size: 18),
                    const SizedBox(width: 4),
                    Text(formatSession(d)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ReadingTimeTracker(
        session: _session,
        child: Column(
          children: [
            ListenableBuilder(
              listenable: wirdStore,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.wirdToday(
                              formatAmount(wirdStore.todayAmount),
                              formatAmount(wirdStore.amount),
                              unitLabel(l10n, wirdStore.unit),
                            ),
                          ),
                        ),
                        Text('${(wirdStore.todayRatio * 100).round()} %'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: wirdStore.todayRatio,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      remainingLabel,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: text.allVerses.length,
                  onPageChanged: (i) => _onPageChanged(text, i),
                  itemBuilder: (context, i) =>
                      _VerseCard(riwaya: widget.riwaya, text: text, index: i),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    // « Précédent » côté début de lecture (droite en arabe).
                    OutlinedButton(
                      onPressed: _index > 0 ? _previous : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 52),
                      ),
                      child: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_forward
                            : Icons.arrow_back,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _finish(text),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          backgroundColor: ImtidadColors.gold,
                          foregroundColor: Colors.black87,
                          textStyle: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(l10n.imDone),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: () => _next(text),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 52),
                      ),
                      child: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_back
                            : Icons.arrow_forward,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.riwaya,
    required this.text,
    required this.index,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = text.allVerses[index];
    final sura = text.suras[v.sura - 1];
    return ListenableBuilder(
      listenable: Listenable.merge([likedStore, bookmarkStore, appSettings]),
      builder: (context, _) {
        final liked = likedStore.contains(riwaya, v.sura, v.number);
        final marked = bookmarkStore.contains(riwaya, v.sura, v.number);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: marked
                            ? l10n.bookmarkRemove
                            : l10n.bookmarkAdd,
                        icon: Icon(
                          marked ? Icons.bookmark : Icons.bookmark_border,
                          color: ImtidadColors.gold,
                        ),
                        onPressed: () =>
                            bookmarkStore.toggle(riwaya, v.sura, v.number),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              sura.headers.isNotEmpty
                                  ? sura.headers.first
                                  : '${sura.number}',
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: riwaya.fontFamily,
                                fontSize: 20,
                              ),
                            ),
                            Text(
                              l10n.verseOf(v.number, sura.verses.length),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: liked ? l10n.unlike : l10n.like,
                        icon: Icon(
                          liked ? Icons.favorite : Icons.favorite_border,
                          color: liked ? Colors.redAccent : null,
                        ),
                        onPressed: () =>
                            likedStore.toggle(riwaya, v.sura, v.number),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    '${v.text}${v.endMarker}',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: riwaya.fontFamily,
                      fontSize: 28 * appSettings.quranScale,
                      height: 2,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
