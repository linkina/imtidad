import '../app/device.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../hifz/hifz_setup_screen.dart' show passageLabel;
import '../hifz/hifz_store.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'ai_tasmi3.dart';
import 'listen_sheet.dart';
import 'recitation_player.dart';
import 'recording_source.dart';
import 'speech_locale.dart';
import 'tasmi3.dart';

enum _Mode { live, record }

/// Tasmi3 : réciter un passage de mémoire. En direct, l'app suit la
/// récitation mot par mot et vibre à chaque erreur sans montrer le bon
/// mot ; on peut aussi s'enregistrer pour se réécouter.
class Tasmi3Screen extends StatefulWidget {
  const Tasmi3Screen({
    super.key,
    required this.riwaya,
    required this.text,
    required this.indexes,
  });

  final Riwaya riwaya;
  final QuranText text;
  final List<int> indexes;

  @override
  State<Tasmi3Screen> createState() => _Tasmi3ScreenState();
}

class _Tasmi3ScreenState extends State<Tasmi3Screen> {
  _Mode _mode = _Mode.live;

  // ---- Enregistrement ----
  final _recorder = AudioRecorder();

  /// Réécoute de l'enregistrement : sur le lecteur unique de l'app.
  AudioPlayer get _mine => RecitationPlayer.instance.sharedPlayer;

  /// Identifiant de l'enregistrement en cours (change à chaque prise).
  String? _recordId;
  bool _recording = false;
  String? _recordPath;
  Duration _elapsed = Duration.zero;
  Timer? _timer;
  bool _showText = false;

  // ---- Détection en direct ----
  final _speech = SpeechToText();
  bool _speechReady = false;
  String? _localeId;
  bool _listening = false;
  bool _finished = false;
  bool _showAll = false;
  String? _speechError;

  late final List<String> _words = [
    for (final i in widget.indexes) ...widget.text.allVerses[i].text.split(' '),
  ];

  /// Verset de chaque mot (index dans [Tasmi3Screen.indexes]).
  late final List<int> _wordVerse = [
    for (var k = 0; k < widget.indexes.length; k++)
      for (final _ in widget.text.allVerses[widget.indexes[k]].text.split(' '))
        k,
  ];

  /// Ce qui est sûr (résultats définitifs) et ce qui est affiché (avec la
  /// phrase en cours).
  late Tasmi3Tracker _base = Tasmi3Tracker(_words);
  late Tasmi3Tracker _view = _base.copy();

  /// Erreurs déjà signalées (vibration), gardées même si la reconnaissance
  /// corrige ensuite sa phrase.
  final _signaled = <int>{};

  /// Phrase en cours (résultat partiel) pas encore validée par un résultat
  /// définitif. Le téléphone coupe parfois l'écoute sans valider : elle
  /// est alors gardée, sinon on reviendrait en arrière.
  List<String> _pending = const [];

  /// Faute en cours : l'écoute est arrêtée sur ces mots, puis le bon mot
  /// s'affiche et on reprend au mot suivant.
  Set<int>? _fault;
  Timer? _faultTimer;

  static const faultPause = Duration(seconds: 3);

  /// Mode sans IA : mots de la session d'écoute déjà comparés au texte.
  int _judged = 0;

  /// Mode sans IA : la phrase en cours n'a pas changé depuis ce délai,
  /// on la compare au texte sans attendre la fin de la session.
  Timer? _pauseTimer;
  static const pauseJudge = Duration(milliseconds: 1500);

  /// Mode sans IA : la dernière comparaison a trouvé des fautes.
  bool _pauseErrors = false;

  // ---- Tasmi3 IA (Hafs, hors ligne, téléchargé seulement sur demande) ----
  final _aiModel = AiTasmi3Model.instance;
  AiTasmi3Session? _ai;
  bool _useAi = true;
  bool _aiPreparing = false;

  /// Passage impossible à suivre avec le moteur (plusieurs sourates, 15:7)
  /// ou démarrage raté : on reste sur la reconnaissance du téléphone.
  bool _aiUnavailable = false;

  /// Hafs, et Warsh à l'essai (le moteur suit le texte Hafs).
  bool get _aiPossible => AiTasmi3Model.supported;

  bool get _aiActive =>
      _aiPossible &&
      _useAi &&
      !_aiUnavailable &&
      _aiModel.isInstalled == true &&
      !_aiModel.downloading;

  static int get _aiMegabytes =>
      (AiTasmi3Model.totalBytes / (1024 * 1024)).round();

  @override
  void initState() {
    super.initState();
    _aiModel.addListener(_onAiModel);
    if (_aiPossible) _aiModel.installed().then((_) => _onAiModel());
  }

  void _onAiModel() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _faultTimer?.cancel();
    _pauseTimer?.cancel();
    _aiModel.removeListener(_onAiModel);
    _ai?.dispose();
    _timer?.cancel();
    _recorder.dispose();
    _listening = false;
    _speech.cancel();
    RecitationPlayer.instance.stop();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final l10n = AppLocalizations.of(context);
    if (!await _recorder.hasPermission()) {
      _snack(l10n.tasmi3MicDenied);
      return;
    }
    await RecitationPlayer.instance.stop();
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/tasmi3.m4a';
    await _recorder.start(const RecordConfig(), path: path);
    _elapsed = Duration.zero;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed += const Duration(seconds: 1));
    });
    setState(() {
      _recording = true;
      _recordPath = null;
      _showText = false;
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    final path = await _recorder.stop();
    setState(() {
      _recording = false;
      _recordPath = path;
      _recordId = 'tasmi3:${DateTime.now().millisecondsSinceEpoch}';
      _showText = true;
    });
  }

  /// L'enregistrement est-il la source chargée dans le lecteur ?
  bool get _mineLoaded => isRecordingLoaded(_mine.sequence, _recordId);

  Future<void> _playMine(String title) async {
    final path = _recordPath;
    final id = _recordId;
    if (path == null || id == null) return;
    if (!_mineLoaded) {
      // Arrête la récitation éventuelle, puis charge l'enregistrement.
      await RecitationPlayer.instance.stop();
      await _mine.setAudioSource(
        recordingSource(path, id: id, title: title, web: kIsWeb),
      );
    } else if (_mine.processingState == ProcessingState.completed) {
      await _mine.seek(Duration.zero);
    }
    await _mine.play();
  }

  // ---- Détection en direct ----

  Future<bool> _prepareSpeech() async {
    if (_speechReady) return true;
    final l10n = AppLocalizations.of(context);
    final ok = await _speech.initialize(
      onError: (e) {
        // « pas de parole » ou délai : on relance tant que l'élève récite.
        if (e.errorMsg == 'error_no_match' ||
            e.errorMsg == 'error_speech_timeout') {
          return;
        }
        if (isLanguageError(e.errorMsg)) {
          // Le téléphone refuse vraiment l'arabe : on arrête et on le dit.
          if (mounted) {
            setState(() => _listening = false);
            _snack(AppLocalizations.of(context).tasmi3NoArabic);
          }
          return;
        }
        if (mounted) setState(() => _speechError = e.errorMsg);
      },
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') &&
            mounted &&
            _listening &&
            !_finished) {
          Future.delayed(const Duration(milliseconds: 250), () {
            if (mounted &&
                _listening &&
                !_finished &&
                _fault == null &&
                !_speech.isListening) {
              _commitPending();
              _listenOnce();
            }
          });
        } else if ((s == 'done' || s == 'notListening') &&
            mounted &&
            !_listening) {
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && !_listening && _fault == null) _commitPending();
          });
        }
      },
    );
    if (!ok) {
      _snack(l10n.tasmi3SpeechUnavailable);
      return false;
    }
    // La liste peut être vide ou incomplète (Android 13 et plus) : elle
    // sert seulement à choisir la variante d'arabe, jamais à bloquer.
    var ids = const <String>[];
    try {
      final locales = await _speech.locales().timeout(
        const Duration(seconds: 3),
      );
      ids = [for (final l in locales) l.localeId];
    } catch (_) {}
    _localeId = pickArabicLocale(ids);
    _speechReady = true;
    return true;
  }

  Future<void> _listenOnce() async {
    _judged = 0;
    _pending = const [];
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
      ),
      onResult: _onResult,
    );
  }

  Future<void> _toggleLive() async {
    if (_fault != null) setState(_revealFault);
    if (_aiActive) return _toggleAi();
    if (_listening) {
      setState(() => _listening = false);
      await _speech.stop();
      return;
    }
    if (!await _prepareSpeech()) return;
    setState(() {
      _listening = true;
      _speechError = null;
    });
    await _listenOnce();
  }

  /// Compare la phrase en cours quand le téléphone a coupé l'écoute sans
  /// résultat définitif.
  void _commitPending() {
    _pauseTimer?.cancel();
    if (_pending.isEmpty || _finished) return;
    _judge(_pending);
    _pending = const [];
    _judged = 0;
  }

  /// Mode sans IA : on écoute sans juger. À chaque pause (résultat
  /// définitif, ou phrase qui ne bouge plus), ce qui a été entendu est
  /// comparé au texte en une fois.
  void _onResult(SpeechRecognitionResult r) {
    if (!mounted || _finished) return;
    final heard = r.recognizedWords
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    _pauseTimer?.cancel();
    if (r.finalResult) {
      _judge(heard);
      _pending = const [];
      _judged = 0;
      return;
    }
    _pending = heard;
    _pauseTimer = Timer(pauseJudge, () {
      if (mounted && !_finished) _judge(_pending);
    });
  }

  /// Compare au texte les mots de la session pas encore comparés.
  void _judge(List<String> heard) {
    if (_finished) return;
    final from = _judged > heard.length ? heard.length : _judged;
    final chunk = heard.sublist(from);
    _judged = heard.length;
    if (chunk.isEmpty) return;
    final before = _base.cursor;
    final fresh = _base.judge(chunk);
    _view = _base.copy();
    if (fresh.isNotEmpty) {
      _signaled.addAll(fresh);
      Device.alert();
    }
    setState(() {
      if (_base.cursor != before) _pauseErrors = fresh.isNotEmpty;
    });
    if (_view.done) _finish();
  }

  /// « Terminer » : en mode sans IA, la phrase en cours est d'abord
  /// comparée.
  void _finishPressed() {
    if (_ai == null || !_aiActive) _commitPending();
    if (!_finished) _finish();
  }

  /// Après chaque mot : à une nouvelle faute, l'écoute s'arrête sur le mot,
  /// on attend [faultPause], le bon mot s'affiche en rouge et on reprend.
  void _checkFault() {
    final fresh = _view.errors.difference(_signaled);
    if (fresh.isEmpty) {
      setState(() {});
      if (_view.done) _finish();
      return;
    }
    _signaled.addAll(fresh);
    Device.alert();
    _base = _view.copy();
    _pending = const [];
    setState(() => _fault = fresh);
    if (_ai != null && _aiActive) {
      _ai!.pause();
    } else {
      _speech.stop();
    }
    _faultTimer?.cancel();
    _faultTimer = Timer(faultPause, _resumeAfterFault);
  }

  /// Montre le bon mot de la faute en cours.
  void _revealFault() {
    final ks = _fault;
    if (ks == null) return;
    _faultTimer?.cancel();
    _base.reveal(ks);
    _view = _base.copy();
    _fault = null;
  }

  Future<void> _resumeAfterFault() async {
    if (!mounted) return;
    setState(_revealFault);
    if (_view.done) return _finish();
    if (!_listening || _finished) return;
    if (_ai != null && _aiActive) {
      _ai!.resumeAt(_base.cursor);
      await _ai!.start(_onAiWord);
      return;
    }
    for (var i = 0; i < 10 && _speech.isListening; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (mounted && _listening && !_finished && !_speech.isListening) {
      await _listenOnce();
    }
  }

  Future<void> _toggleAi() async {
    final l10n = AppLocalizations.of(context);
    if (_listening) {
      setState(() => _listening = false);
      await _ai?.pause();
      return;
    }
    if (!await _recorder.hasPermission()) {
      _snack(l10n.tasmi3MicDenied);
      return;
    }
    await RecitationPlayer.instance.stop();
    if (_ai == null) {
      setState(() => _aiPreparing = true);
      AiTasmi3Session? session;
      String? problem;
      try {
        session = await AiTasmi3Session.open();
        final verses = [
          for (final i in widget.indexes) widget.text.allVerses[i],
        ];
        // Warsh (essai) : le moteur suit le texte Hafs de la même sourate,
        // et seul le texte Warsh est affiché.
        final warsh = widget.riwaya == Riwaya.warsh;
        final hafs = warsh ? await quranRepository.load(Riwaya.hafs) : null;
        final sura = verses.first.sura;
        final map = await session.setPassage(
          verses,
          warshSura: warsh ? widget.text.suras[sura - 1].verses : null,
          hafsSura: hafs?.suras[sura - 1].verses,
        );
        if (map == null) problem = l10n.tasmi3AiNotForPassage;
      } catch (e) {
        debugPrint('Tasmi3 IA : $e');
        problem = l10n.tasmi3AiError;
      }
      if (problem != null || !mounted) {
        await session?.dispose();
        if (!mounted) return;
        setState(() {
          _aiPreparing = false;
          _aiUnavailable = true;
        });
        _snack(problem!);
        // On continue tout de suite avec la reconnaissance du téléphone.
        return _toggleLive();
      }
      _ai = session;
      setState(() => _aiPreparing = false);
    }
    setState(() {
      _listening = true;
      _speechError = null;
    });
    try {
      await _ai!.start(_onAiWord);
    } catch (e) {
      debugPrint('Tasmi3 IA : $e');
      if (mounted) setState(() => _listening = false);
      _snack(l10n.tasmi3AiError);
    }
  }

  /// Mot du passage reconnu ou sauté par le moteur.
  void _onAiWord(int word, bool missed) {
    if (!mounted || _finished || _fault != null) return;
    if (missed) {
      _base.missed(word);
    } else {
      _base.heard(word);
    }
    _view = _base.copy();
    _checkFault();
  }

  Future<void> _downloadAi() async {
    try {
      await _aiModel.download();
      if (mounted) setState(() => _useAi = true);
    } catch (e) {
      debugPrint('Tasmi3 IA : $e');
      if (mounted) _snack(AppLocalizations.of(context).tasmi3AiDownloadError);
    }
  }

  Future<void> _deleteAi() async {
    final l10n = AppLocalizations.of(context);
    await _ai?.dispose();
    _ai = null;
    await _aiModel.delete();
    _snack(l10n.tasmi3AiDeleted);
  }

  void _hint() {
    _base.hint();
    _view.hint();
    setState(() {});
  }

  Future<void> _finish() async {
    _faultTimer?.cancel();
    _pauseTimer?.cancel();
    _fault = null;
    _listening = false;
    if (_ai != null) await _ai!.pause();
    await _speech.stop();
    if (!mounted) return;
    setState(() {
      _finished = true;
      _base = _view;
    });
  }

  void _restartLive() {
    setState(() {
      _finished = false;
      _showAll = false;
      _base = Tasmi3Tracker(_words);
      _view = _base.copy();
      _signaled.clear();
      _pending = const [];
      _judged = 0;
      _pauseErrors = false;
      _fault = null;
    });
    _faultTimer?.cancel();
    _pauseTimer?.cancel();
    _ai?.restart();
  }

  /// Mots en erreur, y compris ceux signalés puis corrigés par la
  /// reconnaissance.
  Set<int> get _errors => {..._view.errors, ..._signaled};

  int get _correct => [
    for (var i = 0; i < _view.cursor; i++)
      if (!_errors.contains(i) && !_view.hints.contains(i)) i,
  ].length;

  HifzGrade get _suggested {
    final ratio = _words.isEmpty ? 1.0 : _correct / _words.length;
    return ratio >= 0.95
        ? HifzGrade.good
        : ratio >= 0.8
        ? HifzGrade.hesitant
        : HifzGrade.again;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  List<int> get _memorized => [
    for (final i in widget.indexes)
      if (hifzStore.isMemorized(widget.riwaya, i)) i,
  ];

  Future<void> _grade(HifzGrade g) async {
    final mem = _memorized;
    if (_mode == _Mode.live) {
      // Les versets avec une erreur vont dans le journal.
      final withErrors = {
        for (final w in _errors) widget.indexes[_wordVerse[w]],
      };
      for (final i in withErrors) {
        if (mem.contains(i)) await hifzStore.addError(widget.riwaya, i);
      }
    }
    if (mem.isNotEmpty) {
      await hifzStore.grade(widget.riwaya, widget.text, mem, g);
    }
    await _recordTasmi3();
    if (mounted) Navigator.pop(context, true);
  }

  /// Enregistre le tasmi3 ; en détection directe, avec le nombre de mots
  /// vérifiés et d'erreurs (pour le taux d'erreurs de « Mon avancement »).
  Future<void> _recordTasmi3() => _mode == _Mode.live && _finished
      ? hifzStore.recordTasmi3(
          words: _words.length,
          errors: _words.length - _correct,
        )
      : hifzStore.recordTasmi3();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final finished =
        (_mode == _Mode.record && _recordPath != null) ||
        (_mode == _Mode.live && _finished);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.hifzTasmi3Card),
        actions: [
          IconButton(
            tooltip: l10n.audioTitle,
            icon: const Icon(Icons.headphones),
            onPressed: () => showListenSheet(
              context,
              riwaya: widget.riwaya,
              text: widget.text,
              start: widget.indexes.first,
              end: _sameSuraEnd(),
            ),
          ),
          if (_aiPossible && _aiModel.isInstalled == true)
            PopupMenuButton<void>(
              enabled: !_listening && !_aiPreparing,
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: _deleteAi,
                  child: Text(l10n.tasmi3AiDelete(_aiMegabytes)),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              passageLabel(l10n, widget.text, [
                widget.indexes.first,
                widget.indexes.last,
              ]),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<_Mode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _Mode.live,
                  icon: const Icon(Icons.hearing),
                  label: Text(l10n.tasmi3ModeLive),
                ),
                ButtonSegment(
                  value: _Mode.record,
                  icon: const Icon(Icons.mic_none),
                  label: Text(l10n.tasmi3ModeRecord),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _recording || _listening || _aiPreparing
                  ? null
                  : (s) => setState(() => _mode = s.first),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_mode == _Mode.record) ...[
                  Text(
                    l10n.tasmi3RecordHelp,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._recordBody(l10n, theme),
                ] else
                  ..._liveBody(l10n, theme),
              ],
            ),
          ),
          RecitationBar(text: widget.text),
          if (finished) _gradeBar(l10n, theme),
        ],
      ),
    );
  }

  Widget _gradeBar(AppLocalizations l10n, ThemeData theme) {
    final mem = _memorized;
    final suggested = _mode == _Mode.live ? _suggested : null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: mem.isEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.tasmi3NotInReview,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: SectionColors.hifz,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      await _recordTasmi3();
                      if (mounted) Navigator.pop(context, true);
                    },
                    child: Text(l10n.tasmi3Close),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (suggested != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        l10n.tasmi3Suggested,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                  Row(
                    children: [
                      for (final (g, label, color) in [
                        (HifzGrade.again, l10n.hifzAgain, SectionColors.siyam),
                        (
                          HifzGrade.hesitant,
                          l10n.hifzHesitant,
                          SectionColors.streak,
                        ),
                        (HifzGrade.good, l10n.hifzGood, StyleColors.accentDark),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: suggested == null || suggested == g
                                ? FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: color,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () => _grade(g),
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                : OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: color,
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () => _grade(g),
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  /// Fin de la plage écoutable : la fin du passage s'il reste dans la
  /// sourate du premier verset.
  int? _sameSuraEnd() {
    final first = widget.text.allVerses[widget.indexes.first];
    final last = widget.text.allVerses[widget.indexes.last];
    return first.sura == last.sura ? widget.indexes.last : null;
  }

  List<Widget> _recordBody(AppLocalizations l10n, ThemeData theme) => [
    Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: FilledButton(
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: _recording
                ? SectionColors.siyam
                : SectionColors.hifz,
            foregroundColor: Colors.white,
          ),
          onPressed: _recording ? _stopRecording : _startRecording,
          child: Icon(_recording ? Icons.stop : Icons.mic, size: 48),
        ),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      _recording
          ? '${l10n.tasmi3Recording} · ${_fmt(_elapsed)}'
          : _recordPath == null
          ? l10n.tasmi3TapToRecord
          : l10n.tasmi3Recorded(_fmt(_elapsed)),
      textAlign: TextAlign.center,
    ),
    if (_recordPath != null) ...[
      const SizedBox(height: 12),
      StreamBuilder<PlayerState>(
        stream: _mine.playerStateStream,
        builder: (context, snap) {
          final s = snap.data;
          final playing =
              _mineLoaded &&
              (s?.playing ?? false) &&
              s?.processingState != ProcessingState.completed;
          return OutlinedButton.icon(
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            label: Text(l10n.tasmi3PlayMine),
            onPressed: () async {
              if (playing) {
                await _mine.pause();
              } else {
                await _playMine(l10n.tasmi3PlayMine);
              }
            },
          );
        },
      ),
    ],
    const SizedBox(height: 12),
    SwitchListTile(
      value: _showText,
      title: Text(l10n.tasmi3ShowText),
      onChanged: (v) => setState(() => _showText = v),
    ),
    if (_showText) _passageText(theme),
  ];

  List<Widget> _liveBody(AppLocalizations l10n, ThemeData theme) {
    if (_finished) {
      return [
        Text(
          l10n.tasmi3Score(_correct, _words.length),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.tasmi3Legend,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        _liveText(theme),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            icon: const Icon(Icons.replay),
            label: Text(l10n.retry),
            onPressed: _restartLive,
          ),
        ),
      ];
    }
    final errorNow = _errors.contains(_view.cursor) && !_view.done;
    return [
      if (_aiPossible) ...[_aiCard(l10n, theme), const SizedBox(height: 12)],
      Text(
        _aiActive ? l10n.tasmi3LiveHelp : l10n.tasmi3PauseHelp,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: SizedBox(
          width: 110,
          height: 110,
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              backgroundColor: _listening
                  ? SectionColors.siyam
                  : SectionColors.hifz,
              foregroundColor: Colors.white,
            ),
            onPressed: _aiPreparing || _aiModel.downloading
                ? null
                : _toggleLive,
            child: _aiPreparing
                ? const CircularProgressIndicator(color: Colors.white)
                : Icon(_listening ? Icons.pause : Icons.mic, size: 46),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        _aiPreparing
            ? l10n.tasmi3AiPreparing
            : _listening
            ? l10n.tasmi3Listening
            : l10n.tasmi3TapToRecord,
        textAlign: TextAlign.center,
      ),
      if (_fault != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.tasmi3FaultPause(faultPause.inSeconds),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        )
      else if (!_aiActive && _pauseErrors)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.tasmi3PauseErrors,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        )
      else if (errorNow)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.tasmi3ErrorHere,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      if (_speechError != null)
        Text(
          l10n.tasmi3SpeechError(_speechError!),
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.error),
        ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _liveText(theme),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            icon: Icon(_showAll ? Icons.visibility_off : Icons.visibility),
            label: Text(_showAll ? l10n.tasmi3HideAll : l10n.tasmi3ShowAll),
            onPressed: () => setState(() => _showAll = !_showAll),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.lightbulb_outline),
            label: Text(l10n.tasmi3NextWord),
            onPressed: _view.done ? null : _hint,
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SectionColors.hifz,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.flag_outlined),
            label: Text(l10n.tasmi3Finish),
            onPressed: _finishPressed,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Card(
        color: SectionColors.streak.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            !_aiActive
                ? l10n.tasmi3LiveWarning
                : widget.riwaya == Riwaya.warsh
                ? '${l10n.tasmi3AiWarning}\n\n${l10n.tasmi3AiWarshNote}'
                : l10n.tasmi3AiWarning,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    ];
  }

  /// Carte du tasmi3 IA : proposition de téléchargement, avancement, ou
  /// interrupteur une fois installé.
  Widget _aiCard(AppLocalizations l10n, ThemeData theme) {
    final installed = _aiModel.isInstalled;
    if (installed == null) return const SizedBox.shrink();
    if (_aiModel.downloading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.tasmi3AiDownloading((_aiModel.progress * 100).floor())),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _aiModel.progress),
            ],
          ),
        ),
      );
    }
    if (!installed) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: SectionColors.hifz),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.tasmi3AiTitle,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.tasmi3AiPitch(_aiMegabytes),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.download),
                  label: Text(l10n.tasmi3AiDownload(_aiMegabytes)),
                  onPressed: _listening ? null : _downloadAi,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.auto_awesome, color: SectionColors.hifz),
        title: Text(l10n.tasmi3AiTitle),
        subtitle: Text(
          _aiUnavailable
              ? l10n.tasmi3AiNotForPassage
              : _useAi
              ? l10n.tasmi3AiOn
              : l10n.tasmi3AiOff,
        ),
        value: _useAi && !_aiUnavailable,
        onChanged: _listening || _aiPreparing || _aiUnavailable
            ? null
            : (v) => setState(() => _useAi = v),
      ),
    );
  }

  /// Texte officiel du passage, dévoilé au fil de la récitation. Un mot
  /// faux ou sauté reste caché (case rouge) tant que l'élève ne l'a pas
  /// retrouvé, sauf s'il choisit d'afficher le texte.
  Widget _liveText(ThemeData theme) {
    final style = TextStyle(
      fontFamily: widget.riwaya.fontFamily,
      fontSize: 26 * appSettings.quranScale,
      height: 2,
      color: theme.colorScheme.onSurface,
    );
    final errorColor = theme.colorScheme.error;
    const hintColor = SectionColors.streak;
    final hiddenBox = style.copyWith(
      color: Colors.transparent,
      backgroundColor: errorColor.withValues(alpha: 0.25),
    );
    final v = _view;
    final errors = _errors;
    final spans = <InlineSpan>[];
    var w = 0;
    for (final i in widget.indexes) {
      final verse = widget.text.allVerses[i];
      final words = verse.text.split(' ');
      final firstWord = w;
      for (final word in words) {
        final k = w++;
        TextStyle? s;
        if (_finished && v.hints.contains(k) && !errors.contains(k)) {
          s = style.copyWith(color: hintColor);
        } else if (_finished) {
          s = k >= v.cursor
              ? (errors.contains(k)
                    ? style.copyWith(color: errorColor)
                    : style.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.35,
                        ),
                      ))
              : errors.contains(k)
              ? style.copyWith(color: errorColor)
              : v.hints.contains(k)
              ? style.copyWith(color: hintColor)
              : style.copyWith(color: StyleColors.accentDark);
        } else if (k < v.cursor) {
          if (v.skipped.contains(k) && !_showAll) {
            s = hiddenBox;
          } else if (errors.contains(k)) {
            s = style.copyWith(color: errorColor);
          } else if (v.hints.contains(k)) {
            s = style.copyWith(color: hintColor);
          } else {
            s = style.copyWith(color: StyleColors.accentDark);
          }
        } else if (k == v.cursor && v.hints.contains(k)) {
          s = style.copyWith(color: hintColor);
        } else if (k == v.cursor && errors.contains(k) && !_showAll) {
          s = hiddenBox;
        } else if (_showAll) {
          s = style.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
          );
        }
        if (s == null) continue;
        spans
          ..add(TextSpan(text: word, style: s))
          ..add(const TextSpan(text: ' '));
      }
      // Le numéro du verset apparaît une fois le verset récité.
      if (_finished || _showAll || v.cursor >= firstWord + words.length) {
        spans.add(TextSpan(text: '${verse.endMarker} ', style: style));
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }

  /// Texte du passage, pour vérifier après l'enregistrement.
  Widget _passageText(ThemeData theme) {
    final style = TextStyle(
      fontFamily: widget.riwaya.fontFamily,
      fontSize: 26 * appSettings.quranScale,
      height: 2,
      color: theme.colorScheme.onSurface,
    );
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (final i in widget.indexes)
            TextSpan(
              text:
                  '${widget.text.allVerses[i].text}'
                  '${widget.text.allVerses[i].endMarker} ',
            ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
