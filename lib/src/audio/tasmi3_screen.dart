import '../app/usage_stats.dart';
import '../app/device.dart';

import 'dart:async';
import 'dart:math' show max, min;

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
import '../quran/sura_names.dart';
import '../quran/text_tools.dart' show searchKey;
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
  /// Attente sur un mot raté avant de l'afficher (citée dans le guide).
  static const faultPause = Duration(seconds: 5);

  const Tasmi3Screen({
    super.key,
    required this.riwaya,
    required this.text,
    required this.indexes,
    this.onLiveScore,
    this.remember = true,
  });

  final Riwaya riwaya;
  final QuranText text;
  final List<int> indexes;

  /// Appelé en fin de séance suivie en direct, avec la part de mots récités
  /// sans erreur ni indice (0 à 1). Sert au hifz du cercle.
  final ValueChanged<double>? onLiveScore;

  /// Garder ce passage comme dernière récitation. Non pour la correction
  /// d'un verset raté : on perdrait le fil de la vraie récitation.
  final bool remember;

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

  /// Passages récités à la suite : un seul quand les versets se suivent,
  /// souvent plusieurs pour la révision du jour.
  late final List<List<int>> _runs = consecutiveRuns(widget.indexes);

  /// Rang du premier verset de chaque passage de [_runs].
  late final List<int> _runVerse = () {
    var k = 0;
    return [for (final r in _runs) (k += r.length) - r.length];
  }();

  /// Premier mot de chaque passage de [_runs].
  late final List<int> _runWord = [
    for (final k in _runVerse) _wordVerse.indexOf(k),
  ];

  /// Passage où l'élève en est (le premier une fois le tasmi3 fini).
  int get _run {
    if (_mode != _Mode.live || _finished) return 0;
    final w = _lastWord;
    return _runWord.lastIndexWhere((first) => first <= w);
  }

  /// Basmala du document (paragraphe qui suit le titre), absente pour
  /// At-Tawba et pour Al-Fatiha en Hafs où elle est le premier verset.
  String? _basmala(int sura) {
    final headers = widget.text.suras[sura - 1].headers;
    return headers.length > 1 ? headers[1] : null;
  }

  /// Mots qu'on peut dire avant le premier mot d'une nouvelle sourate sans
  /// faute : sa basmala, dite ou non.
  late final Map<int, List<String>> _allowedBefore = () {
    final result = <int, List<String>>{};
    var w = 0;
    for (final i in widget.indexes) {
      final verse = widget.text.allVerses[i];
      final basmala = _basmala(verse.sura);
      if (w > 0 && verse.number == 1 && basmala != null) {
        result[w] = basmala.split(' ');
      }
      w += verse.text.split(' ').length;
    }
    return result;
  }();

  Tasmi3Tracker _newTracker() => Tasmi3Tracker(
    _words,
    allowedBefore: _allowedBefore,
    passageStarts: _runWord.skip(1).toSet(),
  );

  /// Ce qui est sûr (résultats définitifs) et ce qui est affiché (avec la
  /// phrase en cours).
  late Tasmi3Tracker _base = _newTracker();
  late Tasmi3Tracker _view = _base.copy();

  /// Erreurs déjà signalées (vibration).
  final _signaled = <int>{};

  /// Phrase en cours (résultat partiel) pas encore validée par un résultat
  /// définitif. Le téléphone coupe parfois l'écoute sans valider : elle
  /// est alors gardée, sinon on reviendrait en arrière.
  List<String> _pending = const [];

  /// Mots signalés faux puis bien redits : ils ne comptent plus comme faux.
  final _corrected = <int>{};

  /// Faute en cours : le micro continue d'écouter. Si l'élève redit bien le
  /// mot, on reprend aussitôt ; sinon le bon mot s'affiche après
  /// [Tasmi3Screen.faultPause] et on reprend au mot suivant.
  Set<int>? _fault;

  /// Téléphone : la phrase coupée par une faute est déjà jugée, on ignore
  /// ses derniers résultats jusqu'à la nouvelle écoute.
  bool _dropResults = false;
  Timer? _faultTimer;
  Timer? _watchdog;
  bool _relaunching = false;

  /// Repère invisible posé sur le mot attendu : l'écran le suit pour que
  /// le mot en cours reste visible, même dans une très longue sourate.
  final _cursorKey = GlobalKey();
  (int, bool)? _followed;

  // ---- Tasmi3 IA (Hafs, hors ligne, téléchargé seulement sur demande) ----
  final _aiModel = AiTasmi3Model.instance;
  AiTasmi3Session? _ai;
  bool _aiPreparing = false;

  /// Passage impossible à suivre avec le moteur (15:7 par exemple)
  /// ou démarrage raté : on reste sur la reconnaissance du téléphone.
  bool _aiUnavailable = false;

  /// Hafs, et Warsh à l'essai (le moteur suit le texte Hafs).
  bool get _aiPossible => AiTasmi3Model.supported;

  bool get _aiActive =>
      _aiPossible &&
      !_aiUnavailable &&
      _aiModel.isInstalled == true &&
      !_aiModel.downloading;

  static int get _aiMegabytes =>
      (AiTasmi3Model.totalBytes / (1024 * 1024)).round();

  /// L'app peut être fermée sans prévenir une fois en arrière-plan.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_mode == _Mode.live && !_finished) {
          unawaited(_remember());
          unawaited(_addRecited(_reached));
        }
      },
    );
    _aiModel.addListener(_onAiModel);
    if (_aiPossible) _aiModel.installed().then((_) => _onAiModel());
  }

  late final _recitationId = '${hifzStore.now.microsecondsSinceEpoch}';
  bool _finishedOnce = false;

  /// Garde ce qui est récité jusqu'ici, pour le revoir et le continuer.
  /// Un nouvel essai laissé en route ne remplace pas l'essai terminé.
  Future<void> _remember({bool recorded = false}) async {
    if (!widget.remember || (_finishedOnce && !_finished && !recorded)) return;
    final all = recorded || _view.done;
    final words = all ? _words.length : _view.cursor;
    final reached = all ? widget.indexes.length : _reached;
    final at = hifzStore.now;
    final wrong = recorded ? const <int>{} : _errors;
    final helped = recorded ? const <int>{} : {..._view.hints};
    // Une récitation gardée est une suite de versets : une par passage.
    for (final (n, run) in _runs.indexed) {
      final verses = min(reached - _runVerse[n], run.length);
      if (verses <= 0) break;
      final from = _runWord[n];
      final to = n + 1 < _runs.length ? _runWord[n + 1] : _words.length;
      Set<int> inRun(Set<int> all) => {
        for (final w in all)
          if (w >= from && w < to) w - from,
      };
      await hifzStore.saveRecitation(
        HifzRecitation(
          id: _runs.length == 1 ? _recitationId : '$_recitationId-$n',
          riwaya: widget.riwaya,
          at: at.add(Duration(microseconds: n)),
          first: run.first,
          last: run.last,
          next: run.first + verses,
          words: min(words, to) - from,
          wrong: inRun(wrong),
          helped: inRun(helped),
        ),
      );
    }
  }

  /// Versets entrés en révision grâce à ce tasmi3.
  final _added = <int>{};

  /// L'élève les a retirés : un nouvel essai ne les remet pas.
  bool _addRefused = false;

  /// Pour annoncer l'ajout après la fermeture d'un tasmi3 interrompu.
  late ScaffoldMessengerState _messenger;
  late AppLocalizations _l10n;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
    _l10n = AppLocalizations.of(context);
  }

  /// Fait entrer en révision les versets récités parmi les [count] premiers.
  Future<void> _addRecited(int count) async {
    if (_addRefused) return;
    final recited = _recitedVerses(count);
    _added.addAll(
      recited.where((i) => !hifzStore.isMemorized(widget.riwaya, i)),
    );
    await hifzStore.addRecited(widget.riwaya, widget.text, recited);
  }

  /// Versets vraiment récités parmi les [count] premiers : pas ceux dont
  /// aucun mot n'a été dit juste (sautés, ou montrés mot à mot). Un verset
  /// d'un ou deux mots suit le reste, car un seul mot mal entendu ne dit
  /// rien.
  List<int> _recitedVerses(int count) {
    final total = List.filled(count, 0);
    final right = List.filled(count, 0);
    for (var w = 0; w < _words.length && _wordVerse[w] < count; w++) {
      if (searchKey(_words[w]).isEmpty) continue;
      total[_wordVerse[w]]++;
      if (!_errors.contains(w) && !_view.hints.contains(w)) {
        right[_wordVerse[w]]++;
      }
    }
    return [
      for (var k = 0; k < count; k++)
        if (right[k] > 0 || total[k] <= 2) widget.indexes[k],
    ];
  }

  Future<void> _removeAdded() async {
    final done = hifzStore.removeRecited(widget.riwaya, {..._added});
    _addRefused = true;
    _added.clear();
    await done;
    if (mounted) setState(() {});
  }

  Future<void> _addBack() async {
    _addRefused = false;
    await _addRecited(_reached);
    if (mounted) setState(() {});
  }

  /// Tasmi3 interrompu : l'ajout est annoncé sur la page d'où l'on vient.
  Future<void> _addOnLeave(int count) async {
    final messenger = _messenger, l10n = _l10n, riwaya = widget.riwaya;
    await _addRecited(count);
    if (_added.isEmpty || _finishedOnce || !messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.tasmi3Added(_added.length)),
        persist: false,
        action: SnackBarAction(
          label: l10n.tasmi3AddedRemove,
          onPressed: () => hifzStore.removeRecited(riwaya, _added),
        ),
      ),
    );
  }

  /// Nombre de versets récités en entier, depuis le début du passage.
  int get _reached =>
      _view.done ? widget.indexes.length : _wordVerse[_lastWord];

  /// Mot où l'élève en est, tant que le passage n'est pas fini.
  int get _lastWord => min(_view.cursor, _words.length - 1);

  void _onAiModel() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _list.dispose();
    if (_mode == _Mode.live && !_finished) {
      unawaited(_remember());
      // Versets récités en entier avant l'arrêt.
      final n = _reached;
      if (n > 0) {
        unawaited(
          hifzStore.recordMissed(
            widget.riwaya,
            widget.indexes.take(n),
            _missedVerses,
          ),
        );
        unawaited(_addOnLeave(n));
      }
    }
    _faultTimer?.cancel();
    _watchdog?.cancel();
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
          Future.delayed(const Duration(milliseconds: 250), _relaunch);
        } else if ((s == 'done' || s == 'notListening') &&
            mounted &&
            !_listening) {
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && !_listening) _commitPending();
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

  /// Relance l'écoute si le téléphone l'a coupée alors que l'élève récite
  /// encore (fréquent sur les longues sourates).
  Future<void> _relaunch() async {
    if (_relaunching ||
        !mounted ||
        !_listening ||
        _finished ||
        _aiActive ||
        _speech.isListening) {
      return;
    }
    _relaunching = true;
    try {
      _commitPending();
      if (mounted && _listening && !_finished) await _listenOnce();
    } finally {
      _relaunching = false;
    }
  }

  Future<void> _listenOnce() async {
    // Filet de sécurité : si aucune relance n'a eu lieu (statut perdu,
    // téléphone occupé), on vérifie toutes les 2 secondes.
    _watchdog ??= Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted && _listening) _relaunch();
    });
    try {
      await _listen();
    } catch (e) {
      debugPrint('Tasmi3 écoute : $e');
    }
  }

  Future<void> _listen() async {
    _dropResults = false;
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

  /// Valide la phrase en cours quand le téléphone a coupé l'écoute sans
  /// résultat définitif.
  void _commitPending() {
    if (_pending.isEmpty || _finished) return;
    _base.feed(_pending);
    _pending = const [];
    _view = _base.copy();
    _checkFault();
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted || _finished || _dropResults) return;
    final heard = r.recognizedWords
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (r.finalResult) {
      _pending = const [];
      _base.feed(heard);
      _view = _base.copy();
    } else {
      // Les deux derniers mots d'une phrase en cours peuvent encore
      // changer : on ne les juge pas encore.
      _pending = heard;
      // Pendant une faute, on attend souvent un seul mot : on lit tout.
      final wait = _fault == null ? 2 : 0;
      _view = _base.copy()
        ..feed(
          heard.length <= wait
              ? const []
              : heard.sublist(0, heard.length - wait),
        );
    }
    _checkFault();
  }

  /// Après chaque mot : une faute bien redite s'efface ; à une nouvelle
  /// faute, le téléphone vibre et on attend la correction.
  void _checkFault() {
    _acceptCorrections();
    final fresh = _view.errors.difference(_signaled).difference(_corrected);
    if (fresh.isNotEmpty) {
      _signaled.addAll(fresh);
      Device.alert();
      final open = {...?_fault, ...fresh};
      setState(() => _fault = open);
      _faultTimer?.cancel();
      _faultTimer = Timer(Tasmi3Screen.faultPause, _resumeAfterFault);
      if (_ai == null || !_aiActive) {
        // La phrase entendue jusqu'ici est jugée : nouvelle écoute.
        _base = _view.copy()..retry.addAll(open);
        _view = _base.copy();
        _pending = const [];
        _dropResults = true;
        _speech.stop();
      }
      return;
    }
    // L'élève a continué sans s'arrêter : on le suit, le mot reste faux.
    final fault = _fault;
    if (fault != null && _view.cursor > fault.reduce(max) + _movedOn) {
      _revealFault();
    }
    setState(() {});
    if (_view.done && _fault == null) _finish();
  }

  /// Nombre de mots récités après une faute qui montrent que l'élève
  /// continue au lieu de se corriger.
  static const _movedOn = 6;

  void _acceptCorrections() {
    final ok = _signaled.difference(_view.errors);
    if (ok.isEmpty) return;
    _signaled.removeAll(ok);
    _corrected.addAll(ok);
    final left = _fault?.difference(ok);
    if (left == null) return;
    if (left.isEmpty) _faultTimer?.cancel();
    _fault = left.isEmpty ? null : left;
  }

  /// Montre le bon mot de la faute en cours.
  void _revealFault() {
    final ks = _fault;
    if (ks == null) return;
    _faultTimer?.cancel();
    _base.reveal(ks);
    _view.reveal(ks);
    _fault = null;
  }

  void _resumeAfterFault() {
    if (!mounted) return;
    setState(_revealFault);
    if (_view.done) _finish();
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
        final ok = await session.setPassage(
          verses,
          warshSura: warsh ? (s) => widget.text.suras[s - 1].verses : null,
          hafsSura: hafs == null ? null : (s) => hafs.suras[s - 1].verses,
        );
        if (!ok) problem = l10n.tasmi3AiNotForPassage;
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
    // « J'écoute » ne s'affiche qu'une fois le micro ouvert : sinon le
    // premier mot est perdu.
    setState(() => _aiPreparing = true);
    var ready = false;
    try {
      await _ai!.start(_onAiWord);
      ready = true;
    } catch (e) {
      debugPrint('Tasmi3 IA : $e');
      _snack(l10n.tasmi3AiError);
    }
    if (!mounted) return;
    setState(() {
      _aiPreparing = false;
      _listening = ready;
      _speechError = null;
    });
  }

  /// Mot du passage reconnu ou sauté par le moteur.
  void _onAiWord(int word, bool missed) {
    if (!mounted || _finished) return;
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
      if (mounted) setState(() {});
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
    // Si l'indice fait passer à la sourate suivante, le moteur suit.
    if (_ai != null && _aiActive) _ai!.keepUpWith(_base.cursor);
    setState(() {});
  }

  /// Défilement de l'écran : remonté en haut à la fin pour montrer le
  /// résultat (le texte suivi pendant la récitation peut l'avoir caché).
  final _list = ScrollController();

  Future<void> _finish() async {
    _faultTimer?.cancel();
    _fault = null;
    _listening = false;
    if (_ai != null) await _ai!.pause();
    await _speech.stop();
    if (!mounted) return;
    // « Terminer » peut arriver avant la fin du passage : seuls les versets
    // récités comptent.
    final reached = _reached;
    final adding = _addRecited(reached);
    setState(() {
      _finished = true;
      _finishedOnce = true;
      _base = _view;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _list.hasClients) _list.jumpTo(0);
    });
    await adding;
    await _remember();
    await hifzStore.recordMissed(
      widget.riwaya,
      widget.indexes.take(reached),
      _missedVerses,
    );
  }

  /// Recommencer pendant la lecture : on coupe l'écoute, puis on repart
  /// du premier mot.
  Future<void> _restartFromStart() async {
    if (_listening) {
      setState(() => _listening = false);
      if (_ai != null && _aiActive) {
        await _ai!.pause();
      } else {
        await _speech.stop();
      }
    }
    if (mounted) _restartLive();
  }

  void _restartLive() {
    setState(() {
      _finished = false;
      _showAll = false;
      _base = _newTracker();
      _view = _base.copy();
      _signaled.clear();
      _corrected.clear();
      _pending = const [];
      _fault = null;
      _followed = null;
    });
    _faultTimer?.cancel();
    _ai?.restart();
  }

  /// Mots en erreur, sauf ceux que l'élève a bien redits.
  Set<int> get _errors =>
      {..._view.errors, ..._signaled}.difference(_corrected);

  int get _correct => [
    for (var i = 0; i < _view.cursor; i++)
      if (!_errors.contains(i) && !_view.hints.contains(i)) i,
  ].length;

  HifzGrade get _suggested {
    final ratio = _view.cursor == 0 ? 1.0 : _correct / _view.cursor;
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

  /// Versets que la note concerne : en direct, seulement ceux récités.
  List<int> get _memorized => [
    for (final i in widget.indexes.take(
      _mode == _Mode.live ? _reached : widget.indexes.length,
    ))
      if (hifzStore.isMemorized(widget.riwaya, i)) i,
  ];

  /// Versets avec un mot faux, oublié ou montré par l'app. Un mot que
  /// l'élève a corrigé seul ne compte pas.
  Set<int> get _missedVerses => {
    for (final w in {..._errors, ..._view.hints}) widget.indexes[_wordVerse[w]],
  };

  Future<void> _grade(HifzGrade g) async {
    // Enregistré : rien n'est vérifié, c'est la note qui dit que le passage
    // a été récité.
    if (_mode == _Mode.record) {
      await hifzStore.addRecited(widget.riwaya, widget.text, widget.indexes);
    }
    final mem = _memorized;
    if (mem.isNotEmpty) {
      await hifzStore.grade(
        widget.riwaya,
        widget.text,
        mem,
        g,
        journal: _mode != _Mode.live,
      );
    }
    await _recordTasmi3();
    if (mounted) Navigator.pop(context, true);
  }

  /// Enregistre le tasmi3 ; en détection directe, avec le nombre de mots
  /// vérifiés et d'erreurs (pour le taux d'erreurs de « Mon avancement »).
  Future<void> _recordTasmi3() async {
    if (_mode == _Mode.record) await _remember(recorded: true);
    if (_mode == _Mode.live && _finished && _words.isNotEmpty) {
      widget.onLiveScore?.call(_correct / _words.length);
    }
    return _recordTasmi3Stats();
  }

  Future<void> _recordTasmi3Stats() => _mode == _Mode.live && _finished
      ? hifzStore.recordTasmi3(
          words: _view.cursor,
          errors: _view.cursor - _correct,
        )
      : hifzStore.recordTasmi3();

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.tasmi3, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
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
              start: _runs[_run].first,
              end: _sameSuraEnd(_runs[_run]),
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
              _title(l10n),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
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
              controller: _list,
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

  /// Fermer sans noter.
  Future<void> _close() async {
    await _recordTasmi3();
    if (mounted) Navigator.pop(context, true);
  }

  /// Ce que devient le passage en révision, avec le choix inverse.
  Widget _reviewLine(
    String text,
    String action,
    VoidCallback onTap,
    TextStyle? style,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        const Icon(Icons.event_repeat, size: 18, color: SectionColors.hifz),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: style)),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );

  Widget _gradeBar(AppLocalizations l10n, ThemeData theme) {
    final mem = _memorized;
    final record = _mode == _Mode.record;
    // Avant la note d'un enregistrement, ou après un retrait.
    final fresh = record && mem.length < widget.indexes.length;
    final small = theme.textTheme.bodySmall;
    final suggested = _mode == _Mode.live ? _suggested : null;
    // Refaire le même passage sans sortir (détection directe terminée).
    final restart = _mode == _Mode.live && _finished
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
              icon: const Icon(Icons.replay),
              label: Text(l10n.retry),
              onPressed: _restartLive,
            ),
          )
        : null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: mem.isEmpty && !record
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?restart,
                  if (_addRefused)
                    _reviewLine(
                      l10n.tasmi3Removed,
                      l10n.tasmi3AddBack,
                      _addBack,
                      small,
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: SectionColors.hifz,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _close,
                    child: Text(l10n.tasmi3Close),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?restart,
                  if (fresh)
                    _reviewLine(
                      l10n.tasmi3GradeAdds,
                      l10n.tasmi3CloseNoAdd,
                      _close,
                      small,
                    )
                  else if (!record && _added.isNotEmpty)
                    _reviewLine(
                      l10n.tasmi3Added(_added.length),
                      l10n.tasmi3AddedRemove,
                      _removeAdded,
                      small,
                    )
                  else if (!record && _addRefused)
                    _reviewLine(
                      l10n.tasmi3Removed,
                      l10n.tasmi3AddBack,
                      _addBack,
                      small,
                    ),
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

  /// Le passage récité ; quand il y en a plusieurs, celui où l'élève en
  /// est et son rang, ou tous une fois le tasmi3 fini.
  String _title(AppLocalizations l10n) {
    final labels = [for (final r in _runs) passageLabel(l10n, widget.text, r)];
    if (labels.length == 1) return labels.single;
    return _mode == _Mode.live && !_finished
        ? '${labels[_run]}\n${_run + 1} / ${labels.length}'
        : labels.join('\n');
  }

  /// Fin de la plage écoutable : la fin du passage s'il reste dans la
  /// sourate du premier verset.
  int? _sameSuraEnd(List<int> run) {
    final first = widget.text.allVerses[run.first];
    final last = widget.text.allVerses[run.last];
    return first.sura == last.sura ? run.last : null;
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
          l10n.tasmi3Score(_correct, _view.cursor),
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
      ];
    }
    return [
      if (_aiPossible) ...[_aiCard(l10n, theme), const SizedBox(height: 12)],
      Text(
        l10n.tasmi3LiveHelp,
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
      _liveStatus(l10n, theme),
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
          OutlinedButton.icon(
            icon: const Icon(Icons.replay),
            label: Text(l10n.tasmi3Restart),
            onPressed: _aiPreparing ? null : _restartFromStart,
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SectionColors.hifz,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.flag_outlined),
            label: Text(l10n.tasmi3Finish),
            onPressed: _finish,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Card(
        color: SectionColors.streak.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _aiActive ? l10n.tasmi3AiWarning : l10n.tasmi3LiveWarning,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    ];
  }

  /// Ce que fait l'app (« J'écoute… ») ou, pendant une faute, la consigne.
  /// La place du plus long des deux est toujours réservée : sinon le texte
  /// récité saute quand la consigne paraît, puis quand le mot s'affiche.
  Widget _liveStatus(AppLocalizations l10n, ThemeData theme) {
    final errorNow = _errors.contains(_view.cursor) && !_view.done;
    final errorStyle = TextStyle(
      color: theme.colorScheme.error,
      fontWeight: FontWeight.w600,
    );
    return IndexedStack(
      alignment: Alignment.topCenter,
      index: _fault == null ? 0 : 1,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _aiPreparing
                  ? l10n.tasmi3AiPreparing
                  : _listening
                  ? l10n.tasmi3Listening
                  : l10n.tasmi3TapToRecord,
              textAlign: TextAlign.center,
            ),
            if (_fault == null && errorNow)
              Text(
                l10n.tasmi3ErrorHere,
                textAlign: TextAlign.center,
                style: errorStyle,
              ),
            if (_speechError != null)
              Text(
                l10n.tasmi3SpeechError(_speechError!),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
        Text(
          l10n.tasmi3FaultPause(Tasmi3Screen.faultPause.inSeconds),
          textAlign: TextAlign.center,
          style: errorStyle,
        ),
      ],
    );
  }

  /// Carte du tasmi3 IA : proposition de téléchargement ou avancement.
  /// Une fois installé, l'IA est toujours utilisée (sans interrupteur) ;
  /// la reconnaissance du téléphone ne sert qu'en secours.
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
    if (!_aiUnavailable) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.auto_awesome, color: SectionColors.hifz),
        title: Text(l10n.tasmi3AiTitle),
        subtitle: Text(l10n.tasmi3AiNotForPassage),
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
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    var w = 0;
    for (final i in widget.indexes) {
      final verse = widget.text.allVerses[i];
      final words = verse.text.split(' ');
      final firstWord = w;
      if (_startsBlock(verse, i)) {
        final start = _blockStart(verse, i, style, theme);
        if (start.isNotEmpty) {
          if (spans.isNotEmpty) blocks.add(_richBlock(spans));
          spans = <InlineSpan>[];
          blocks.addAll(start);
        }
      }
      for (final word in words) {
        final k = w++;
        if (!_finished && k == v.cursor) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: SizedBox(key: _cursorKey, width: 0, height: 0),
            ),
          );
        }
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
    _followCursor(v.cursor);
    if (spans.isNotEmpty) blocks.add(_richBlock(spans));
    return Column(children: blocks);
  }

  Widget _richBlock(List<InlineSpan> spans, [TextStyle? style]) => Text.rich(
    TextSpan(style: style, children: spans),
    textAlign: TextAlign.center,
    textDirection: TextDirection.rtl,
  );

  bool _startsBlock(Verse verse, int index) =>
      verse.number == 1 || _runs.any((r) => r.first == index);

  /// Début d'une sourate ou d'un passage de la révision : quand ce n'est pas
  /// le premier, un trait avec son nom le sépare du précédent (et dit où
  /// reprendre) ; puis la basmala au début de la sourate.
  List<Widget> _blockStart(
    Verse verse,
    int index,
    TextStyle style,
    ThemeData theme,
  ) {
    final separate = index != widget.indexes.first;
    final run = _runs.where((r) => r.first == index).firstOrNull;
    // Basmala au début de chaque sourate, en Hafs comme en Warsh.
    final basmala = verse.number == 1 ? _basmala(verse.sura) : null;
    return [
      if (separate)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                const Expanded(child: Divider()),
                Container(
                  constraints: BoxConstraints(maxWidth: box.maxWidth - 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    run == null
                        ? suraName(verse.sura)
                        : passageLabel(
                            AppLocalizations.of(context),
                            widget.text,
                            run,
                          ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: StyleColors.accentDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
        ),
      if (basmala != null)
        Text(
          basmala,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: style.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
    ];
  }

  /// Après une faute ou un nouveau mot, ramène le mot attendu vers le
  /// milieu de l'écran s'il en sort (au lieu de laisser la page sauter).
  void _followCursor(int cursor) {
    final state = (cursor, _fault != null);
    if (_finished || state == _followed || (cursor == 0 && !state.$2)) return;
    _followed = state;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _cursorKey.currentContext;
      if (!mounted || ctx == null) return;
      final marker = ctx.findRenderObject();
      final viewport = Scrollable.maybeOf(ctx)?.context.findRenderObject();
      if (marker is! RenderBox || viewport is! RenderBox) return;
      // On ne bouge que si le mot sort de la zone confortable.
      final y = marker.localToGlobal(Offset.zero, ancestor: viewport).dy;
      final h = viewport.size.height;
      if (y > h * 0.15 && y < h * 0.7) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.4,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Texte du passage, pour vérifier après l'enregistrement.
  Widget _passageText(ThemeData theme) {
    final style = TextStyle(
      fontFamily: widget.riwaya.fontFamily,
      fontSize: 26 * appSettings.quranScale,
      height: 2,
      color: theme.colorScheme.onSurface,
    );
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    for (final i in widget.indexes) {
      final verse = widget.text.allVerses[i];
      if (_startsBlock(verse, i)) {
        final start = _blockStart(verse, i, style, theme);
        if (start.isNotEmpty) {
          if (spans.isNotEmpty) blocks.add(_richBlock(spans, style));
          spans = <InlineSpan>[];
          blocks.addAll(start);
        }
      }
      spans.add(TextSpan(text: '${verse.text}${verse.endMarker} '));
    }
    if (spans.isNotEmpty) blocks.add(_richBlock(spans, style));
    return Column(children: blocks);
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
