import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import 'load_error_view.dart';

import '../quran/sura_names.dart';
import '../reports/reports.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/settings.dart';
import '../audio/listen_sheet.dart';
import '../audio/recitation_player.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/similar_verses.dart';
import '../quran/text_tools.dart';
import '../tafsir/tafsir_repository.dart';
import '../tafsir/tafsir_sheet.dart';
import '../wird/wird_store.dart';
import 'bookmarks.dart';
import 'mushaf_reader_screen.dart';
import 'reading_timer.dart';
import 'session_done.dart';
import 'similar_verses_view.dart';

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
  const VerseReaderScreen({
    super.key,
    required this.riwaya,
    this.challenge,
    this.initialIndex,
    this.onRead,
  });

  final Riwaya riwaya;

  /// Défi en cours : seuls les versets de sa sourate défilent, et la
  /// lecture est comptée sans déplacer la position du wird.
  final ChallengeId? challenge;

  /// Verset (index global) affiché à l'ouverture.
  final int? initialIndex;

  /// Lecture d'un autre wird (Ramadan) : les versets lus sont comptés dans
  /// la journée sans déplacer la position du wird, puis passés ici.
  final ValueChanged<List<int>>? onRead;

  @override
  State<VerseReaderScreen> createState() => _VerseReaderScreenState();
}

class _VerseReaderScreenState extends State<VerseReaderScreen> {
  late Future<(QuranText, QuranDivisions?)> _data = _loadData();

  Future<(QuranText, QuranDivisions?)> _loadData() async {
    final text = await quranRepository.load(widget.riwaya);
    await loadNuzulQuietly();
    return (text, await QuranDivisions.load(widget.riwaya, text));
  }

  PageController? _controller;
  int _index = 0;

  /// Premier verset et nombre de versets qui défilent.
  int _first = 0;
  int _count = 0;

  bool get _wird => widget.challenge == null && widget.onRead == null;

  /// Pas de sourate de défi : lecture du wird ou d'un autre wird.
  bool get _wholeQuran => widget.challenge == null;
  final _session = ValueNotifier(Duration.zero);
  final _readThisSession = <int>{};

  /// Hasanat des versets lus pendant la séance (compteur qui s'additionne).
  final _sessionHasanat = ValueNotifier(0);

  void _addToSession(QuranText text, Iterable<int> indexes) {
    for (final i in indexes) {
      if (_readThisSession.add(i)) {
        _sessionHasanat.value += verseHasanat(text.allVerses[i].text);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    RecitationPlayer.instance.addListener(_followAudio);
  }

  /// La page suit le verset récité.
  void _followAudio() {
    final i = RecitationPlayer.instance.currentVerse;
    final c = _controller;
    if (i == null || c == null || !c.hasClients || i == _index) return;
    if (i < _first || i >= _first + _count) return;
    c.animateToPage(
      i - _first,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    RecitationPlayer.instance.removeListener(_followAudio);
    RecitationPlayer.instance.stop();
    _controller?.dispose();
    _session.dispose();
    _sessionHasanat.dispose();
    super.dispose();
  }

  void _init(QuranText text) {
    if (_controller != null) return;
    if (widget.challenge case final c?) {
      final sura = text.suras[c.sura! - 1];
      _first = text.indexOf(sura.number, sura.verses.first.number);
      _count = sura.verses.length;
    } else {
      _first = 0;
      _count = text.allVerses.length;
    }
    _index =
        (widget.initialIndex ??
                (_wird ? wirdStore.position(widget.riwaya) : _first))
            .clamp(_first, _first + _count - 1);
    _controller = PageController(initialPage: _index - _first);
  }

  Future<void> _markRead(QuranText text, int index) async {
    _addToSession(text, [index]);
    await wirdStore.recordRead(widget.riwaya, text, [index], advance: _wird);
    widget.onRead?.call([index]);
  }

  Future<void> _onPageChanged(QuranText text, int page) async {
    final old = _index;
    final i = _first + page;
    setState(() => _index = i);
    // Glisser vers l'avant compte le verset quitté comme lu.
    if (i == old + 1) await _markRead(text, old);
  }

  void _next(QuranText text) {
    if (_index >= _first + _count - 1) {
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
    if (_wholeQuran) {
      await _markRead(text, _index);
    } else {
      // Défi : toute la sourate est notée comme lue.
      final all = [for (var i = 0; i < _count; i++) _first + i];
      _addToSession(text, all);
      await wirdStore.recordRead(widget.riwaya, text, all, advance: false);
    }
    if (!mounted) return;
    await showSessionDone(
      context,
      title: _wholeQuran ? l10n.sessionDone : l10n.challengeDone,
      verses: _readThisSession.length,
      time: _session.value,
      hasanat: _sessionHasanat.value,
      goalLine: _goalLine(l10n, text),
      goalRatio: _goalRatio(text),
    );
    if (mounted) Navigator.of(context).pop();
  }

  ChallengeProgress? _challengeProgress(QuranText text) {
    final c = widget.challenge;
    if (c == null) return null;
    final now = DateTime.now();
    return challengeProgress(
      c,
      wirdStore,
      widget.riwaya,
      text,
      challengeDays(c, now) ?? [DateTime(now.year, now.month, now.day)],
    );
  }

  String _goalLine(AppLocalizations l10n, QuranText text) {
    final p = _challengeProgress(text);
    if (p != null) return l10n.challengeVerses(p.read, p.total);
    return wirdGoalLine(l10n);
  }

  double _goalRatio(QuranText text) =>
      _challengeProgress(text)?.ratio ?? wirdStore.todayRatio;

  /// Passe à l'affichage par pages, au même verset, et garde ce choix.
  Future<void> _switchToPages() async {
    await wirdStore.setVersePerVerse(false);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MushafReaderScreen(
          riwaya: widget.riwaya,
          mode: _wird ? ReaderMode.wird : ReaderMode.challenge,
          challenge: widget.challenge,
          initialVerseIndex: _wird ? null : _index,
          onRead: widget.onRead,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => UsageTracked(
    widget.challenge == null ? UsageScreen.wird : UsageScreen.challenges,
    child: _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: LoadErrorView(
              error: snapshot.error,
              onRetry: () => setState(() => _data = _loadData()),
            ),
          );
        }
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.loading)),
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
    if (div != null && _wird) {
      final h = div.hizbOf(_index);
      final end = h < 60 ? div.hizbStarts[h] : text.allVerses.length;
      remainingLabel = l10n.versesLeftInHizb(end - _index - 1, h);
    } else {
      remainingLabel = l10n.versesLeftInSura(sura.verses.length - v.number);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.challenge == null ? l10n.tabWird : l10n.challengesTitle,
        ),
        actions: [
          IconButton(
            tooltip: l10n.audioTitle,
            icon: const Icon(Icons.headphones),
            onPressed: () => showListenSheet(
              context,
              riwaya: widget.riwaya,
              text: text,
              start: _index,
              end: widget.challenge == null ? null : _first + _count - 1,
            ),
          ),
          IconButton(
            tooltip: l10n.displayPage,
            icon: const Icon(Icons.menu_book),
            onPressed: _switchToPages,
          ),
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
                        Expanded(child: Text(_goalLine(l10n, text))),
                        Text('${(_goalRatio(text) * 100).round()} %'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: _goalRatio(text),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      remainingLabel,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    ValueListenableBuilder(
                      valueListenable: _sessionHasanat,
                      builder: (context, n, _) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.star,
                            size: 16,
                            color: ImtidadColors.gold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.sessionHasanat(
                              compactCount(
                                n,
                                Localizations.localeOf(context).languageCode,
                              ),
                            ),
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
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
                  itemCount: _count,
                  onPageChanged: (i) => _onPageChanged(text, i),
                  itemBuilder: (context, i) => _VerseCard(
                    riwaya: widget.riwaya,
                    text: text,
                    index: _first + i,
                  ),
                ),
              ),
            ),
            RecitationBar(text: text),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                // Comme dans un mushaf, quelle que soit la langue : le verset
                // suivant est à gauche (flèche vers la gauche), le précédent
                // à droite (flèche vers la droite).
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Row(
                    children: [
                      OutlinedButton(
                        onPressed: _index > _first ? _previous : null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 52),
                        ),
                        child: const Icon(Icons.east),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _finish(text),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                            backgroundColor: ImtidadColors.deepGold,
                            foregroundColor: Colors.white,
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: Text(
                            _wholeQuran
                                ? l10n.imDone
                                : l10n.challengeFinishSura,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () => _next(text),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 52),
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

  Future<void> _showSimilar(BuildContext context) async {
    final target = await showPopupSheet<int>(
      context,
      builder: (context) => UsageTracked(
        UsageScreen.similar,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              SimilarVersesList(
                riwaya: riwaya,
                text: text,
                index: index,
                onOpen: (i) => Navigator.pop(context, i),
              ),
            ],
          ),
        ),
      ),
    );
    if (target == null || !context.mounted) return;
    await openSimilarVerse(context, riwaya, target);
  }

  @override
  Widget build(BuildContext context) {
    final similar = similarVerses(riwaya, index).length;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final v = text.allVerses[index];
    final sura = text.suras[v.sura - 1];
    final nuzul = tafsirRepository.nuzulOrNull?.ofVerse(
      riwaya,
      v.sura,
      v.number,
    );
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
                      ReportButton(
                        kind: ReportKind.verse,
                        target: '${v.sura}:${v.number}',
                        title: l10n.verseRef(
                          suraName(v.sura),
                          v.sura,
                          v.number,
                        ),
                        riwaya: riwaya.name,
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  // Début de sourate : paragraphes officiels qui suivent le
                  // titre (la basmala), tels que le document les donne.
                  if (v.number == 1) ...[
                    NuzulSuraButton(riwaya: riwaya, sura: v.sura),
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
                  ],
                  // Verset en bleu : l'appui ouvre les versets similaires, comme
                  // dans la lecture par pages.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: similar > 0 ? () => _showSimilar(context) : null,
                    child: Text(
                      '${v.text}${v.endMarker}',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: riwaya.fontFamily,
                        fontSize: 28 * appSettings.quranScale,
                        height: 2,
                        color:
                            similarColorOf(context, riwaya, index) ??
                            theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (similar > 0) ...[
                    const SizedBox(height: 12),
                    // Même bleu que le verset : le bouton explique la couleur.
                    Directionality(
                      textDirection:
                          Localizations.localeOf(context).languageCode == 'ar'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: FilledButton.icon(
                        onPressed: () => _showSimilar(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: tint(
                            similarVerseColor(theme.brightness),
                            theme.brightness,
                          ),
                          foregroundColor: similarVerseColor(theme.brightness),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: const Icon(Icons.compare_arrows),
                        label: Text(l10n.similarTitle(similar)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Le lecteur défile en RTL : on remet le sens de la langue.
                  Directionality(
                    textDirection:
                        Localizations.localeOf(context).languageCode == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.star_outline,
                              size: 16,
                              color: ImtidadColors.gold,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.verseHasanatLabel(
                                compactCount(
                                  verseHasanat(v.text),
                                  Localizations.localeOf(context).languageCode,
                                ),
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => showTafsirSheet(
                                context,
                                riwaya: riwaya,
                                text: text,
                                index: index,
                              ),
                              icon: const Icon(Icons.menu_book_outlined),
                              label: Text(l10n.tafsirTitle),
                            ),
                            if (nuzul != null && nuzul.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () => showNuzulSheet(
                                  context,
                                  riwaya: riwaya,
                                  sura: v.sura,
                                  verse: v.number,
                                ),
                                icon: const Icon(Icons.history_edu),
                                label: Text(l10n.nuzulVerseTitle),
                              ),
                          ],
                        ),
                      ],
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
