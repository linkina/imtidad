import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../audio/listen_sheet.dart' show SpeedSelector;
import '../audio/recitation.dart';
import '../audio/listen_flow.dart';
import '../audio/recitation_player.dart';
import '../audio/reciter_picker.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/similar_verses.dart';
import '../reader/similar_verses_view.dart';
import '../tafsir/tafsir_sheet.dart';
import 'hifz_session_screen.dart';
import 'hifz_setup_screen.dart' show passageLabel;
import 'hifz_store.dart';

/// Apprendre : chaque verset est écouté plusieurs fois, les mots peuvent
/// disparaître au fil des écoutes. Rien n'entre en révision sans l'accord
/// de l'élève, demandé en quittant l'écran.
class LearnScreen extends StatefulWidget {
  const LearnScreen({
    super.key,
    required this.riwaya,
    required this.text,
    required this.indexes,
    this.onLearned,
    this.player,
  });

  /// Lecteur de l'app, sauf dans les tests.
  final RecitationPlayer? player;

  /// Appelé quand l'utilisatrice confirme en partant avoir appris les
  /// versets (hifz du cercle).
  final VoidCallback? onLearned;

  final Riwaya riwaya;
  final QuranText text;

  /// Versets consécutifs (index globaux).
  final List<int> indexes;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  final _controller = PageController();
  late final _player = widget.player ?? RecitationPlayer.instance;
  late final List<Reciter> _reciters = recitersFor(widget.riwaya);
  late Reciter? _reciter = _reciters.firstOrNull;

  int _page = 0;
  HideLevel _hide = HideLevel.none;
  final _revealed = <int, Set<int>>{};

  int _repeat = 3;
  int _pauseSeconds = 1;
  int _rangeRepeat = 1;
  double _speed = 1.0;
  bool _progressive = true;

  /// Versets vus pendant la séance.
  final _worked = <int>{};

  /// Le changement de page vient du lecteur (pas d'un geste).
  bool _followingPlayer = false;
  bool _asked = false;

  /// Une fenêtre (tafsir, passages similaires) est ouverte : l'écoute attend.
  bool _holding = false;
  bool _resumeAfter = false;

  @override
  void initState() {
    super.initState();
    _worked.add(widget.indexes.first);
    _player.addListener(_onPlayer);
    if (_reciters.isNotEmpty) {
      ReciterPrefs.load(widget.riwaya, _reciters).then((r) {
        if (mounted) setState(() => _reciter = r);
      });
    }
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _player.stop();
    _controller.dispose();
    super.dispose();
  }

  void _onPlayer() {
    if (!mounted) return;
    if (_holding) _hold();
    final v = _player.currentVerse;
    if (v != null) {
      final p = widget.indexes.indexOf(v);
      if (p >= 0 && p != _page) {
        _followingPlayer = true;
        _controller
            .animateToPage(
              p,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            )
            .whenComplete(() => _followingPlayer = false);
      }
      if (_progressive && _repeat > 1) {
        final rep = _player.repetition;
        final level = rep * 3 <= _repeat
            ? HideLevel.none
            : rep * 3 <= _repeat * 2
            ? HideLevel.end
            : HideLevel.all;
        if (level != _hide) {
          _hide = level;
          _revealed.clear();
        }
      }
    }
    setState(() {});
  }

  Future<void> _togglePlay() async {
    final reciter = _reciter;
    if (reciter == null) return;
    if (_player.active) {
      await _player.toggle();
      return;
    }
    await startRecitation(
      context,
      PlaybackPlan(
        from: widget.indexes[_page],
        // En révision, on n'écoute pas les versets entre deux passages.
        to: consecutiveRuns(widget.indexes.sublist(_page)).first.last,
        verseRepeat: _repeat,
        rangeRepeat: _rangeRepeat,
        pause: Duration(seconds: _pauseSeconds),
        speed: _speed,
      ),
      reciter,
      widget.text,
    );
  }

  void _hold() {
    if (!_player.active || !_player.playing) return;
    _resumeAfter = true;
    _player.pause();
  }

  /// Ouvre une fenêtre : l'écoute et les répétitions s'arrêtent, puis
  /// reprennent au même endroit à la fermeture. Une écoute déjà en pause
  /// le reste.
  Future<void> _whilePaused(Future<void> Function() open) async {
    if (_holding) return;
    _holding = true;
    _resumeAfter = false;
    _hold();
    try {
      await open();
    } finally {
      _holding = false;
      if (mounted && _resumeAfter) _player.resume();
    }
  }

  void _showTafsir(int index) => _whilePaused(
    () => showTafsirSheet(
      context,
      riwaya: widget.riwaya,
      text: widget.text,
      index: index,
      hideVerse: _hide != HideLevel.none,
    ),
  );

  void _showSimilar(int index) => _whilePaused(
    () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            // Sans lien vers la lecture : la séance reste ouverte.
            SimilarVersesList(
              riwaya: widget.riwaya,
              text: widget.text,
              index: index,
            ),
          ],
        ),
      ),
    ),
  );

  /// Boutons sous le verset. Ils ne montrent rien du texte masqué.
  Widget _verseButtons(int index) {
    final l10n = AppLocalizations.of(context);
    final similar = similarVerses(widget.riwaya, index).length;
    // Les versets défilent en RTL : on remet le sens de la langue.
    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar'
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: () => _showTafsir(index),
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(l10n.tafsirTitle),
          ),
          if (similar > 0)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: similarVerseColor(
                  Theme.of(context).brightness,
                ),
              ),
              onPressed: () => _showSimilar(index),
              icon: const Icon(Icons.compare_arrows),
              label: Text(l10n.similarTitle(similar)),
            ),
        ],
      ),
    );
  }

  void _go(int delta) {
    final p = _page + delta;
    if (p < 0 || p >= widget.indexes.length) return;
    _controller.animateToPage(
      p,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  /// En quittant : afficher ce qui a été travaillé et demander l'accord.
  Future<void> _leave() async {
    if (_asked) return;
    await _player.stop();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final fresh = [
      for (final i in _worked.toList()..sort())
        if (!hifzStore.isMemorized(widget.riwaya, i)) i,
    ];
    if (fresh.isEmpty) {
      _asked = true;
      Navigator.pop(context);
      return;
    }
    final passages = HifzStore.passages(widget.text, fresh);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          icon: const Icon(Icons.psychology, color: SectionColors.hifz),
          title: Text(l10n.learnEndTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.learnEndWorked),
              const SizedBox(height: 8),
              for (final p in passages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.bookmark_added_outlined,
                        size: 18,
                        color: SectionColors.hifz,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          passageLabel(l10n, widget.text, p),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Text(l10n.learnEndQuestion),
              const SizedBox(height: 4),
              Text(
                l10n.learnEndNoHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.learnEndNo),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SectionColors.hifz,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.learnEndYes),
            ),
          ],
        );
      },
    );
    // Fenêtre fermée sans réponse : on reste sur l'écran.
    if (ok == null || !mounted) return;
    if (ok) {
      widget.onLearned?.call();
      await hifzStore.markLearned(widget.riwaya, fresh);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.learnAdded(fresh.length))));
      }
    }
    _asked = true;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _settings() async {
    if (_player.active) await _player.stop();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          final l10n = AppLocalizations.of(context);
          final theme = Theme.of(context);
          void set(VoidCallback f) {
            setState(f);
            setSheet(() {});
          }

          Widget choices<T>(
            String title,
            List<T> values,
            T selected,
            String Function(T) label,
            void Function(T) onSelect,
          ) {
            return ListTile(
              title: Text(title),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in values)
                      ChoiceChip(
                        label: Text(label(v)),
                        selected: v == selected,
                        selectedColor: SectionColors.hifz.withValues(
                          alpha: 0.25,
                        ),
                        onSelected: (_) => set(() => onSelect(v)),
                      ),
                  ],
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.learnSettings,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  if (_reciter != null)
                    ReciterTile(
                      reciters: _reciters,
                      selected: _reciter!,
                      onChanged: (r) => set(() => _reciter = r),
                    ),
                  choices<int>(
                    l10n.learnRepeat,
                    const [1, 3, 5, 7, 10, 20],
                    _repeat,
                    (n) => '$n',
                    (n) => _repeat = n,
                  ),
                  choices<int>(
                    l10n.learnPause,
                    const [0, 1, 2, 3, 5, 10],
                    _pauseSeconds,
                    (n) => '$n s',
                    (n) => _pauseSeconds = n,
                  ),
                  choices<int>(
                    l10n.learnRangeRepeat,
                    const [1, 2, 3, 5],
                    _rangeRepeat,
                    (n) => '×$n',
                    (n) => _rangeRepeat = n,
                  ),
                  ListTile(
                    title: Text(l10n.audioSpeed),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SpeedSelector(
                        value: _speed,
                        onChanged: (s) => set(() => _speed = s),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    value: _progressive,
                    activeThumbColor: SectionColors.hifz,
                    title: Text(l10n.learnProgressive),
                    subtitle: Text(l10n.learnProgressiveSub),
                    onChanged: (v) => set(() => _progressive = v),
                  ),
                  if (_reciter != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(
                        _reciter!.credit,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final playing = _player.active && _player.playing;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.hifzLearn),
              Text(
                passageLabel(l10n, widget.text, [
                  widget.indexes.first,
                  widget.indexes.last,
                ]),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: l10n.learnSettings,
              icon: const Icon(Icons.tune),
              onPressed: _settings,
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
                onSelectionChanged: (s) => setState(() {
                  _hide = s.first;
                  _revealed.clear();
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                playing && _repeat > 1
                    ? '${_page + 1} / ${widget.indexes.length} · '
                          '${l10n.learnListening(_player.repetition, _repeat)}'
                    : '${_page + 1} / ${widget.indexes.length}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: widget.indexes.length,
                  onPageChanged: (p) {
                    setState(() {
                      _page = p;
                      _worked.add(widget.indexes[p]);
                    });
                    // Un geste de l'élève arrête l'écoute en cours.
                    if (!_followingPlayer && _player.active) _player.stop();
                  },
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
                      footer: _verseButtons(i),
                    );
                  },
                ),
              ),
            ),
            if (_reciter == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  l10n.learnNoReciter,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    // Comme dans un mushaf : suivant à gauche.
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            iconSize: 28,
                            onPressed: _page > 0 ? () => _go(-1) : null,
                            icon: const Icon(Icons.east),
                          ),
                          const SizedBox(width: 24),
                          SizedBox(
                            width: 72,
                            height: 72,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: EdgeInsets.zero,
                                backgroundColor: SectionColors.hifz,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _reciter == null ? null : _togglePlay,
                              // Le triangle suit le sens de lecture : en arabe
                              // il pointe vers la gauche.
                              child: Transform.flip(
                                flipX:
                                    !playing &&
                                    Directionality.of(context) ==
                                        TextDirection.rtl,
                                child: Icon(
                                  playing ? Icons.pause : Icons.play_arrow,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          IconButton.outlined(
                            iconSize: 28,
                            onPressed: _page < widget.indexes.length - 1
                                ? () => _go(1)
                                : null,
                            icon: const Icon(Icons.west),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: SectionColors.hifz,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _leave,
                      child: Text(l10n.tasmi3Finish),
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
