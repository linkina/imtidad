import 'package:flutter/gestures.dart';

import 'package:material_ui/material_ui.dart';

import 'load_error_view.dart';

import '../audio/listen_sheet.dart';
import '../audio/recitation_player.dart';
import '../audio/tasmi3_screen.dart';
import '../hifz/learn_screen.dart';
import '../reports/reports.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/usage_stats.dart';
import '../app/popup.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/similar_verses.dart';
import '../quran/text_tools.dart';
import '../wird/wird_store.dart';
import 'bookmarks.dart';
import 'bookmarks_screen.dart';
import 'go_to_sheet.dart';
import 'reading_timer.dart';
import 'search_screen.dart';
import 'session_done.dart';
import 'similar_verses_view.dart';
import 'verse_reader_screen.dart';
import '../quran/sura_names.dart';
import '../tafsir/tafsir_repository.dart';
import '../tafsir/tafsir_sheet.dart';

/// wird : avance la position du wird. free : lecture libre, non comptée.
/// challenge : lecture comptée pour un défi, sans déplacer le wird.
enum ReaderMode { wird, free, challenge }

/// Demande comment lire : « Continuer mon wird » (les pages lues comptent)
/// ou « Lecture libre » (rien n'est compté). Null si la fenêtre est fermée
/// sans choix.
Future<ReaderMode?> chooseReaderMode(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return showDialog<ReaderMode>(
    context: context,
    builder: (context) => PopupDialog(
      icon: Icons.auto_stories,
      title: Text(l10n.readerChooseMode),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final (mode, icon, color, title, sub) in [
            (
              ReaderMode.wird,
              Icons.track_changes,
              SectionColors.wird,
              l10n.readerModeWird,
              l10n.readerModeWirdSub,
            ),
            (
              ReaderMode.free,
              Icons.auto_stories,
              SectionColors.coran,
              l10n.readerModeFree,
              l10n.readerModeFreeSub,
            ),
          ])
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: PopupAction(
                icon: icon,
                color: color,
                label: title,
                subtitle: sub,
                onTap: () => Navigator.pop(context, mode),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Demande le mode, puis ouvre le wird ou le Coran complet en lecture
/// libre, dans la riwaya choisie en haut de l'écran.
Future<void> openQuranReader(BuildContext context) async {
  final mode = await chooseReaderMode(context);
  if (mode == null || !context.mounted) return;
  if (mode == ReaderMode.wird) return openWird(context);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          MushafReaderScreen(riwaya: appSettings.riwaya, mode: mode),
    ),
  );
}

/// Ouvre un verset similaire en lecture libre, par-dessus la lecture en
/// cours : le retour ramène au verset de départ, sans rien compter.
Future<void> openSimilarVerse(
  BuildContext context,
  Riwaya riwaya,
  int index,
) async {
  // Sinon la nouvelle page suivrait la récitation en cours.
  await RecitationPlayer.instance.stop();
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MushafReaderScreen(
        riwaya: riwaya,
        mode: ReaderMode.free,
        initialVerseIndex: index,
      ),
    ),
  );
}

/// Lecture page par page, selon les pages officielles du mushaf.
class MushafReaderScreen extends StatefulWidget {
  const MushafReaderScreen({
    super.key,
    required this.riwaya,
    required this.mode,
    this.initialVerseIndex,
    this.challenge,
    this.onRead,
    this.inTab = false,
  });

  final Riwaya riwaya;
  final ReaderMode mode;

  /// Verset à afficher à l'ouverture. Par défaut : position du wird, ou
  /// dernière page de lecture libre.
  final int? initialVerseIndex;

  /// Défi en cours (mode challenge).
  final ChallengeId? challenge;

  /// Lecture d'un autre wird (Ramadan, en mode challenge sans défi) : les
  /// versets lus sont comptés dans la journée, puis passés ici.
  final ValueChanged<List<int>>? onRead;

  /// Affiché dans l'onglet Coran de la barre du bas : pas de bouton retour.
  final bool inTab;

  @override
  State<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends State<MushafReaderScreen> {
  late Future<(QuranText, QuranDivisions?)> _data = _loadData();

  final _player = RecitationPlayer.instance;
  QuranText? _text;

  /// Dernier verset suivi pendant l'écoute : la page ne tourne qu'au
  /// changement de verset, pour laisser feuilleter pendant l'écoute.
  int? _followed;

  @override
  void initState() {
    super.initState();
    _player.addListener(_followAudio);
  }

  /// Pendant l'écoute, la page suit le verset récité.
  void _followAudio() {
    final i = _player.currentVerse;
    final text = _text;
    if (i == null || i == _followed || text == null || !mounted) return;
    _followed = i;
    final page = text.allVerses[i].page;
    if (page == _page || page < _firstPage || page > _lastPage) return;
    _controller?.animateToPage(
      page - _firstPage,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<(QuranText, QuranDivisions?)> _loadData() async {
    final text = await quranRepository.load(widget.riwaya);
    final divisions = await QuranDivisions.load(widget.riwaya, text);
    await loadNuzulQuietly();
    return (text, divisions);
  }

  PageController? _controller;
  int _page = 1;

  /// Pages qui défilent : tout le mushaf, ou seulement celles de la sourate
  /// du défi.
  int _firstPage = 1;
  int _lastPage = 1;

  /// Sourate seule affichée (mode défi) : les versets d'autres sourates
  /// sur les mêmes pages sont masqués.
  int? get _onlySura => widget.challenge?.sura;

  bool get _wird => widget.mode == ReaderMode.wird;
  bool get _counted => widget.mode != ReaderMode.free;

  /// Wird habituel ou de Ramadan : « J'ai fini » en bas de l'écran. Un défi
  /// a son propre bouton, la lecture libre n'est pas comptée.
  bool get _canFinish => _counted && widget.challenge == null;

  /// Séance en cours, pour le bilan de fin : temps et versets lus.
  final _session = ValueNotifier(Duration.zero);
  final _readThisSession = <int>{};

  Future<void> _record(QuranText text, List<int> read) async {
    _readThisSession.addAll(read);
    await wirdStore.recordRead(widget.riwaya, text, read, advance: _wird);
    widget.onRead?.call(read);
  }

  /// « J'ai fini » : la page affichée compte comme lue, puis bilan de la
  /// séance et retour.
  Future<void> _finish(QuranText text) async {
    await _record(text, _pageIndexes(text, _page).toList());
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    await showSessionDone(
      context,
      title: l10n.sessionDone,
      verses: _readThisSession.length,
      time: _session.value,
      hasanat: _readThisSession.fold(
        0,
        (n, i) => n + verseHasanat(text.allVerses[i].text),
      ),
      goalLine: wirdGoalLine(l10n),
      goalRatio: wirdStore.todayRatio,
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _init(QuranText text) {
    _text = text;
    if (_controller != null) return;
    _firstPage = 1;
    _lastPage = text.pageCount;
    if (_onlySura case final n?) {
      final sura = text.suras[n - 1];
      _firstPage = sura.verses.first.page;
      _lastPage = sura.verses.last.page;
    }
    final verse =
        widget.initialVerseIndex ??
        (_wird ? wirdStore.position(widget.riwaya) : null);
    _page = verse != null
        ? text.allVerses[verse.clamp(0, text.allVerses.length - 1)].page
        : appSettings.lastFreePage(widget.riwaya).clamp(1, text.pageCount);
    _page = _page.clamp(_firstPage, _lastPage);
    _controller = PageController(initialPage: _page - _firstPage);
  }

  @override
  void dispose() {
    _player.removeListener(_followAudio);
    _player.stop();
    _controller?.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _onPageChanged(QuranText text, int index) async {
    final newPage = _firstPage + index;
    final old = _page;
    setState(() => _page = newPage);
    if (_counted && newPage == old + 1) {
      // Page tournée vers l'avant : la page quittée compte comme lue.
      await _record(text, _pageIndexes(text, old).toList());
    } else if (widget.mode == ReaderMode.free) {
      await appSettings.setLastFreePage(widget.riwaya, newPage);
    }
  }

  /// Passe à l'affichage verset par verset et garde ce choix.
  Future<void> _switchToVerses(QuranText text) async {
    await wirdStore.setVersePerVerse(true);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => VerseReaderScreen(
          riwaya: widget.riwaya,
          challenge: widget.challenge,
          initialIndex: _wird ? null : text.firstIndexOnPage(_page),
          onRead: widget.onRead,
        ),
      ),
    );
  }

  Iterable<int> _pageIndexes(QuranText text, int page) {
    final first = text.firstIndexOnPage(page);
    return [
      for (var i = 0; i < text.versesOnPage(page).length; i++)
        if (_onlySura == null || text.allVerses[first + i].sura == _onlySura)
          first + i,
    ];
  }

  void _jumpToVerse(QuranText text, int index) {
    final page = text.allVerses[index].page;
    _controller?.jumpToPage(page.clamp(_firstPage, _lastPage) - _firstPage);
  }

  /// Versets de la page de [index], à partir de [index].
  List<int> _restOfPage(QuranText text, int index) => [
    for (final i in _pageIndexes(text, text.allVerses[index].page))
      if (i >= index) i,
  ];

  /// Réglages d'écoute à partir de [start] (début de la page par défaut),
  /// avec les passages proposés : fin de la page, de la sourate, du juz'.
  Future<void> _listen(
    QuranText text,
    QuranDivisions? divisions, [
    int? start,
  ]) async {
    final l10n = AppLocalizations.of(context);
    final page = _pageIndexes(text, _page).toList();
    if (page.isEmpty) return;
    final from = start ?? page.first;
    final v = text.allVerses[from];
    final sura = text.suras[v.sura - 1];
    final suraEnd = text.indexOf(sura.number, sura.verses.last.number);
    final pageEnd = _restOfPage(text, from).last;
    final ranges = <ListenRange>[
      ListenRange(
        from == page.first ? l10n.audioThisPage : l10n.audioToPageEnd,
        from,
        pageEnd,
      ),
      if (suraEnd != pageEnd) ListenRange(l10n.audioToSuraEnd, from, suraEnd),
    ];
    if (divisions != null && _onlySura == null) {
      final j = divisions.juzOf(from);
      final juzEnd = j < 30
          ? divisions.juzStarts[j] - 1
          : text.allVerses.length - 1;
      if (juzEnd != pageEnd && juzEnd != suraEnd) {
        ranges.add(ListenRange(l10n.audioToJuzEnd, from, juzEnd));
      }
    }
    _followed = null;
    await showListenSheet(
      context,
      riwaya: widget.riwaya,
      text: text,
      start: from,
      end: pageEnd,
      ranges: ranges,
      title: l10n.pageLabel(text.allVerses[from].page),
    );
  }

  Future<void> _learn(QuranText text, List<int> indexes) async {
    if (indexes.isEmpty) return;
    await _player.stop();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            LearnScreen(riwaya: widget.riwaya, text: text, indexes: indexes),
      ),
    );
  }

  Future<void> _tasmi3(QuranText text, List<int> indexes) async {
    if (indexes.isEmpty) return;
    await _player.stop();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            Tasmi3Screen(riwaya: widget.riwaya, text: text, indexes: indexes),
      ),
    );
  }

  Future<void> _verseActions(
    QuranText text,
    QuranDivisions? divisions,
    int index,
  ) async {
    final l10n = AppLocalizations.of(context);
    final v = text.allVerses[index];
    final marked = bookmarkStore.contains(widget.riwaya, v.sura, v.number);
    final liked = likedStore.contains(widget.riwaya, v.sura, v.number);
    int? similar;
    final nuzul = tafsirRepository.nuzulOrNull?.ofVerse(
      widget.riwaya,
      v.sura,
      v.number,
    );
    final action = await showPopupSheet<String>(
      context,
      title: l10n.verseRef(suraName(v.sura), v.sura, v.number),
      builder: (context) {
        void pick(String action) => Navigator.pop(context, action);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PopupQuick(
                      icon: Icons.headphones,
                      color: SectionColors.coran,
                      label: l10n.verseQuickListen,
                      semantics: l10n.readerListenFromHere,
                      onTap: () => pick('listen'),
                    ),
                    PopupQuick(
                      icon: Icons.menu_book_outlined,
                      color: SectionColors.wird,
                      label: l10n.tafsirTitle,
                      onTap: () => pick('tafsir'),
                    ),
                    PopupQuick(
                      icon: marked ? Icons.bookmark : Icons.bookmark_border,
                      color: SectionColors.bookmarks,
                      label: l10n.verseQuickBookmark,
                      semantics: marked
                          ? l10n.bookmarkRemove
                          : l10n.bookmarkAdd,
                      onTap: () => pick('bookmark'),
                    ),
                    PopupQuick(
                      icon: liked ? Icons.favorite : Icons.favorite_border,
                      color: const Color(0xFFE5486D),
                      label: l10n.verseQuickLike,
                      semantics: liked ? l10n.unlike : l10n.like,
                      onTap: () => pick('like'),
                    ),
                  ],
                ),
              ),
              if (hasSimilarVerses(widget.riwaya, index)) ...[
                SimilarVersesList(
                  riwaya: widget.riwaya,
                  text: text,
                  index: index,
                  onOpen: (i) {
                    similar = i;
                    pick('similar');
                  },
                ),
                const SizedBox(height: 12),
              ],
              PopupGroup(
                children: [
                  if (_counted)
                    PopupAction(
                      icon: Icons.done_all,
                      color: SectionColors.wird,
                      label: l10n.readUpToHere,
                      onTap: () => pick('read'),
                    ),
                  if (nuzul != null && nuzul.isNotEmpty)
                    PopupAction(
                      icon: Icons.history_edu,
                      color: SectionColors.challenges,
                      label: l10n.nuzulVerseTitle,
                      onTap: () => pick('nuzul'),
                    ),
                  if (!_counted) ...[
                    PopupAction(
                      icon: Icons.psychology_outlined,
                      color: SectionColors.hifz,
                      label: l10n.readerLearnFromHere,
                      onTap: () => pick('learn'),
                    ),
                    PopupAction(
                      icon: Icons.mic_none,
                      color: SectionColors.hifz,
                      label: l10n.readerTasmi3FromHere,
                      onTap: () => pick('tasmi3'),
                    ),
                  ],
                  PopupAction(
                    icon: Icons.flag_outlined,
                    label: l10n.reportAction,
                    onTap: () => pick('report'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    if (action == 'similar') {
      await openSimilarVerse(context, widget.riwaya, similar!);
    } else if (action == 'listen') {
      await _listen(text, divisions, index);
    } else if (action == 'tafsir') {
      await showTafsirSheet(
        context,
        riwaya: widget.riwaya,
        text: text,
        index: index,
      );
    } else if (action == 'nuzul') {
      await showNuzulSheet(
        context,
        riwaya: widget.riwaya,
        sura: v.sura,
        verse: v.number,
      );
    } else if (action == 'learn') {
      await _learn(text, _restOfPage(text, index));
    } else if (action == 'tasmi3') {
      await _tasmi3(text, _restOfPage(text, index));
    } else if (action == 'bookmark') {
      await bookmarkStore.toggle(widget.riwaya, v.sura, v.number);
    } else if (action == 'report') {
      await showReportDialog(
        context,
        kind: ReportKind.verse,
        target: '${v.sura}:${v.number}',
        title: l10n.verseRef(suraName(v.sura), v.sura, v.number),
        riwaya: widget.riwaya.name,
      );
    } else if (action == 'like') {
      await likedStore.toggle(widget.riwaya, v.sura, v.number);
    } else if (action == 'read') {
      final first = text.firstIndexOnPage(v.page);
      final read = [
        for (var i = first; i <= index; i++)
          if (_onlySura == null || text.allVerses[i].sura == _onlySura) i,
      ];
      await _record(text, read);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.wirdSaved)));
      }
    }
  }

  Future<void> _displaySettings() async {
    final l10n = AppLocalizations.of(context);
    await showPopupSheet<void>(
      context,
      title: l10n.adhkarDisplay,
      builder: (context) => ListenableBuilder(
        listenable: appSettings,
        builder: (context, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.textSize),
                Slider(
                  min: 0.8,
                  max: 2,
                  divisions: 12,
                  value: appSettings.quranScale,
                  onChanged: appSettings.setQuranScale,
                ),
                Text(l10n.nightMode),
                const SizedBox(height: 8),
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(l10n.themeSystem),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l10n.themeLight),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l10n.themeDark),
                    ),
                  ],
                  selected: {appSettings.themeMode},
                  onSelectionChanged: (s) => appSettings.setThemeMode(s.first),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.similarColor),
                  value: appSettings.colorSimilar,
                  onChanged: appSettings.setColorSimilar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = _buildScreen(context);
    // Dans l'onglet, c'est la barre du bas qui dit quel écran est affiché.
    if (widget.inTab) return screen;
    return UsageTracked(switch (widget.mode) {
      ReaderMode.free => UsageScreen.quran,
      // Wird de Ramadan : mode challenge, sans défi.
      ReaderMode.challenge when widget.challenge != null =>
        UsageScreen.challenges,
      _ => UsageScreen.wird,
    }, child: screen);
  }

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
        return _buildReader(context, text, divisions);
      },
    );
  }

  Widget _buildReader(
    BuildContext context,
    QuranText text,
    QuranDivisions? divisions,
  ) {
    final l10n = AppLocalizations.of(context);
    final first = text.firstIndexOnPage(_page);
    final verse = text.allVerses[first.clamp(0, text.allVerses.length - 1)];
    final sura = text.suras[(_onlySura ?? verse.sura) - 1];
    final info = [
      l10n.pageLabel(_page),
      if (divisions != null) l10n.juzLabel(divisions.juzOf(first)),
      if (divisions != null) l10n.hizbLabel(divisions.hizbOf(first)),
    ].join(' · ');
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.inTab,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sura.headers.isNotEmpty ? sura.headers.first : '${sura.number}',
              style: TextStyle(fontFamily: widget.riwaya.fontFamily),
              textDirection: TextDirection.rtl,
            ),
            Text(info, style: const TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          if (_counted)
            IconButton(
              tooltip: l10n.displayVerse,
              icon: const Icon(Icons.view_carousel_outlined),
              onPressed: () => _switchToVerses(text),
            ),
          if (_onlySura == null) ...[
            IconButton(
              tooltip: l10n.goTo,
              icon: const Icon(Icons.menu_book),
              onPressed: () async {
                final index = await showGoToSheet(
                  context,
                  riwaya: widget.riwaya,
                  text: text,
                  divisions: divisions,
                );
                if (index != null) _jumpToVerse(text, index);
              },
            ),
            IconButton(
              tooltip: l10n.search,
              icon: const Icon(Icons.search),
              onPressed: () async {
                final index = await Navigator.of(context).push<int>(
                  MaterialPageRoute(
                    builder: (_) =>
                        SearchScreen(riwaya: widget.riwaya, text: text),
                  ),
                );
                if (index != null) _jumpToVerse(text, index);
              },
            ),
          ],
          // En lecture libre, « Écouter » est dans les raccourcis du bas.
          if (_counted)
            IconButton(
              tooltip: l10n.audioTitle,
              icon: const Icon(Icons.headphones),
              onPressed: () => _listen(text, divisions),
            ),
          IconButton(
            tooltip: l10n.bookmarks,
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () async {
              final index = await Navigator.of(context).push<int>(
                MaterialPageRoute(
                  builder: (_) =>
                      BookmarksScreen(riwaya: widget.riwaya, text: text),
                ),
              );
              if (index != null) _jumpToVerse(text, index);
            },
          ),
          IconButton(
            tooltip: l10n.display,
            icon: const Icon(Icons.text_fields),
            onPressed: _displaySettings,
          ),
        ],
      ),
      body: ReadingTimeTracker(
        session: _session,
        child: Column(
          children: [
            if (_wird) _WirdBanner(riwaya: widget.riwaya),
            Expanded(
              // Le mushaf se lit de droite à gauche : la page suivante est à
              // gauche, quelle que soit la langue de l'app.
              child: Directionality(
                textDirection: TextDirection.rtl,
                // Glisser aussi à la souris (version web sur ordinateur).
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _lastPage - _firstPage + 1,
                    onPageChanged: (i) => _onPageChanged(text, i),
                    itemBuilder: (context, i) => _MushafPage(
                      riwaya: widget.riwaya,
                      text: text,
                      page: _firstPage + i,
                      onlySura: _onlySura,
                      onVerseTap: (index) =>
                          _verseActions(text, divisions, index),
                    ),
                  ),
                ),
              ),
            ),
            RecitationBar(text: text),
            if (!_counted)
              _PageShortcuts(
                onListen: () => _listen(text, divisions),
                onLearn: () => _learn(text, _pageIndexes(text, _page).toList()),
                onTasmi3: () =>
                    _tasmi3(text, _pageIndexes(text, _page).toList()),
              ),
            if (_canFinish)
              _FinishBar(page: _page, onDone: () => _finish(text)),
            if (widget.challenge case final challenge?)
              _ChallengeBanner(
                riwaya: widget.riwaya,
                text: text,
                challenge: challenge,
              ),
          ],
        ),
      ),
    );
  }
}

/// Raccourcis sous la page (lecture libre) : écouter, mémoriser ou réciter
/// la page affichée.
class _PageShortcuts extends StatelessWidget {
  const _PageShortcuts({
    required this.onListen,
    required this.onLearn,
    required this.onTasmi3,
  });

  final VoidCallback onListen, onLearn, onTasmi3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget item(IconData icon, String label, Color color, VoidCallback f) =>
        Expanded(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: color),
            onPressed: f,
            icon: Icon(icon, size: 20),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        );
    return SafeArea(
      top: false,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              item(
                Icons.headphones,
                l10n.audioTitle,
                SectionColors.wird,
                onListen,
              ),
              item(
                Icons.psychology_outlined,
                l10n.readerShortcutLearn,
                SectionColors.hifz,
                onLearn,
              ),
              item(
                Icons.mic_none,
                l10n.readerShortcutTasmi3,
                SectionColors.adhkar,
                onTasmi3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bas de l'écran du wird par pages : « J'ai fini », avec la page qui sera
/// comptée (on peut s'arrêter juste après avoir tourné la page).
class _FinishBar extends StatelessWidget {
  const _FinishBar({required this.page, required this.onDone});

  final int page;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onDone,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              backgroundColor: ImtidadColors.deepGold,
              foregroundColor: Colors.white,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.imDone,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  l10n.finishCountsPage(page),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WirdBanner extends StatelessWidget {
  const _WirdBanner({required this.riwaya});

  final Riwaya riwaya;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: wirdStore,
      builder: (context, _) => Material(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              const Icon(Icons.track_changes, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.wirdToday(
                    formatRead(wirdStore.todayAmount, wirdStore.unit),
                    formatAmount(wirdStore.amount),
                    unitLabel(l10n, wirdStore.unit),
                  ),
                ),
              ),
              SizedBox(
                width: 60,
                child: LinearProgressIndicator(value: wirdStore.todayRatio),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une page du mushaf : les versets qui y commencent, en texte continu.
class _MushafPage extends StatelessWidget {
  const _MushafPage({
    required this.riwaya,
    required this.text,
    required this.page,
    required this.onVerseTap,
    this.onlySura,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int page;
  final int? onlySura;
  final void Function(int index) onVerseTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = text.firstIndexOnPage(page);
    final verses = text.versesOnPage(page);
    final player = RecitationPlayer.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([appSettings, bookmarkStore, player]),
      builder: (context, _) {
        final reciting = player.currentVerse;
        final size = 24 * appSettings.quranScale;
        final style = TextStyle(
          fontFamily: riwaya.fontFamily,
          fontSize: size,
          height: 1.9,
          color: theme.colorScheme.onSurface,
        );
        final children = <Widget>[];
        var spans = <InlineSpan>[];
        void flush() {
          if (spans.isEmpty) return;
          children.add(
            Text.rich(
              TextSpan(children: spans),
              style: style,
              textAlign: TextAlign.justify,
              textDirection: TextDirection.rtl,
            ),
          );
          spans = <InlineSpan>[];
        }

        for (var k = 0; k < verses.length; k++) {
          final v = verses[k];
          final index = first + k;
          if (onlySura != null && v.sura != onlySura) continue;
          if (v.number == 1) {
            flush();
            children.add(
              _SuraHeader(
                riwaya: riwaya,
                sura: v.sura,
                headers: text.suras[v.sura - 1].headers,
                size: size,
              ),
            );
          }
          final marked = bookmarkStore.contains(riwaya, v.sura, v.number);
          final color = similarColorOf(context, riwaya, index);
          spans.add(
            TextSpan(
              text: '${v.text}${v.endMarker} ',
              style: index == reciting
                  ? TextStyle(
                      color: color,
                      backgroundColor: SectionColors.wird.withValues(
                        alpha: 0.22,
                      ),
                    )
                  : marked
                  ? TextStyle(
                      color: color,
                      backgroundColor: const Color(0x55C9A227),
                    )
                  : color != null
                  ? TextStyle(color: color)
                  : null,
              recognizer: TapGestureRecognizer()
                ..onTap = () => onVerseTap(index),
            ),
          );
        }
        flush();
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Center(
              child: Text('$page', style: theme.textTheme.bodySmall),
            ),
          ),
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: children,
        );
      },
    );
  }
}

/// En-tête de sourate : paragraphes officiels (titre, basmala) tels quels.
class _SuraHeader extends StatelessWidget {
  const _SuraHeader({
    required this.riwaya,
    required this.sura,
    required this.headers,
    required this.size,
  });

  final Riwaya riwaya;
  final int sura;
  final List<String> headers;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          for (var i = 0; i < headers.length; i++)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: i == 0
                  ? BoxDecoration(
                      border: Border.all(color: ImtidadColors.gold, width: 1.5),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: Text(
                headers[i],
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: riwaya.fontFamily,
                  fontSize: size,
                  color: color,
                ),
              ),
            ),
          NuzulSuraButton(riwaya: riwaya, sura: sura),
        ],
      ),
    );
  }
}

/// Affiche 2, 1,5 ou 0,25 sans zéros inutiles.
String formatAmount(double x) {
  final r = (x * 100).round() / 100;
  if (r == r.roundToDouble()) return r.toInt().toString();
  return r.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}

/// Quantité lue : les pages sont comptées en pages entières, sans virgule
/// (choix de Sarah) ; les autres unités gardent les décimales.
String formatRead(double x, WirdUnit unit) =>
    unit == WirdUnit.pages ? '${(x + 1e-9).floor()}' : formatAmount(x);

String unitLabel(AppLocalizations l10n, WirdUnit unit) => switch (unit) {
  WirdUnit.pages => l10n.unitPages,
  WirdUnit.hizb => l10n.unitHizb,
  WirdUnit.juz => l10n.unitJuz,
  WirdUnit.verses => l10n.unitVerses,
};

/// Bas de l'écran en mode défi : versets de la sourate lus, et grand
/// bouton pour noter toute la sourate comme lue (sans déplacer le wird).
class _ChallengeBanner extends StatelessWidget {
  const _ChallengeBanner({
    required this.riwaya,
    required this.text,
    required this.challenge,
  });

  final Riwaya riwaya;
  final QuranText text;
  final ChallengeId challenge;

  @override
  Widget build(BuildContext context) {
    final s = text.suras[challenge.sura! - 1];
    final first = text.indexOf(s.number, s.verses.first.number);
    return ChallengeFinishBar(
      riwaya: riwaya,
      text: text,
      challenge: challenge,
      indexes: [for (var i = 0; i < s.verses.length; i++) first + i],
    );
  }
}

/// Avancement du défi et bouton principal « J'ai lu toute la sourate ».
/// Partagé par la lecture par pages et la lecture verset par verset.
class ChallengeFinishBar extends StatelessWidget {
  const ChallengeFinishBar({
    super.key,
    required this.riwaya,
    required this.text,
    required this.challenge,
    required this.indexes,
    this.onDone,
  });

  final Riwaya riwaya;
  final QuranText text;
  final ChallengeId challenge;
  final List<int> indexes;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: wirdStore,
      builder: (context, _) {
        final now = DateTime.now();
        final days =
            challengeDays(challenge, now) ??
            [DateTime(now.year, now.month, now.day)];
        final p = challengeProgress(challenge, wirdStore, riwaya, text, days);
        return Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.emoji_events,
                        size: 18,
                        color: ImtidadColors.gold,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(l10n.challengeVerses(p.read, p.total)),
                      ),
                      SizedBox(
                        width: 90,
                        child: LinearProgressIndicator(
                          value: p.ratio,
                          minHeight: 6,
                          color: ImtidadColors.gold,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: Icon(p.done ? Icons.check_circle : Icons.done_all),
                      label: Text(
                        p.done ? l10n.challengeDone : l10n.challengeFinishSura,
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        backgroundColor: ImtidadColors.deepGold,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: ImtidadColors.deepGold
                            .withValues(alpha: 0.5),
                        disabledForegroundColor: Colors.white70,
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: p.done
                          ? null
                          : () async {
                              await wirdStore.recordRead(
                                riwaya,
                                text,
                                indexes,
                                advance: false,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.challengeDone)),
                              );
                              onDone?.call();
                            },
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
