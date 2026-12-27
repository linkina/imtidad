import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/usage_stats.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../app/popup.dart';
import '../../app/theme.dart';
import '../../quran/divisions.dart';
import '../../quran/kfgqpc_document.dart';
import '../../quran/quran_repository.dart';
import '../../quran/sura_names.dart';
import '../../reports/reports.dart';
import '../group_backend.dart';
import '../group_models.dart';
import '../groups_screen.dart' show groupRiwaya, showGroupError;
import '../groups_store.dart';
import 'question_editor.dart';
import 'quiz_models.dart';
import 'written_question.dart';

String rhythmLabel(AppLocalizations l10n, QuizRhythm r) =>
    r == QuizRhythm.daily ? l10n.quizDaily : l10n.quizWeekly;

String levelLabel(AppLocalizations l10n, QuizLevel l) => switch (l) {
  QuizLevel.beginner => l10n.quizLevelBeginner,
  QuizLevel.medium => l10n.quizLevelMedium,
  QuizLevel.advanced => l10n.quizLevelAdvanced,
};

String sourceLabel(AppLocalizations l10n, QuizSource s) => switch (s) {
  QuizSource.quran => l10n.quizSourceQuran,
  QuizSource.bank => l10n.quizSourceBank,
  QuizSource.circle => l10n.quizSourceCircle,
};

String themeLabel(AppLocalizations l10n, String theme) => switch (theme) {
  'quran' => l10n.quizThemeQuran,
  'sira' => l10n.quizThemeSira,
  'prophets' => l10n.quizThemeProphets,
  'aqida' => l10n.quizThemeAqida,
  'fiqh' => l10n.quizThemeFiqh,
  'hadith' => l10n.quizThemeHadith,
  'other' => l10n.quizThemeOther,
  _ => l10n.quizThemeAll,
};

/// Nom de chaque langue dans sa propre langue.
String langLabel(String lang) => switch (lang) {
  'ar' => 'العربية',
  'en' => 'English',
  _ => 'Français',
};

/// Couleurs des trophées des trois premiers.
const trophyColors = [
  Color(0xFFD4A017), // or
  Color(0xFF9EA7B0), // argent
  Color(0xFFB0703C), // bronze
];

Widget? trophy(int rank) => rank < 3
    ? Icon(Icons.emoji_events, color: trophyColors[rank], size: 28)
    : null;

/// Carte du quiz dans l'écran du cercle.
class QuizCard extends StatelessWidget {
  const QuizCard({super.key, required this.backend, required this.group});

  final GroupBackend backend;
  final Group group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = group;
    final rhythm = QuizRhythm.parse(g.quizRhythm);
    final period = periodKey(rhythm, DateTime.now());
    final source = QuizSource.parse(g.quizSource);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder(
          stream: backend.myQuizScore(g.id, period),
          builder: (context, snap) {
            final mine = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.quiz_outlined,
                      color: SectionColors.groups,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.quizTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    rhythmLabel(l10n, rhythm),
                    sourceLabel(l10n, source),
                    if (source == QuizSource.bank)
                      themeLabel(l10n, g.quizTheme),
                    if (source != QuizSource.circle)
                      levelLabel(l10n, QuizLevel.parse(g.quizLevel)),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (snap.connectionState == ConnectionState.waiting &&
                    !snap.hasData)
                  const SizedBox(height: 40)
                else if (mine != null && mine.done) ...[
                  Text(
                    source == QuizSource.quran
                        ? l10n.quizMyScore(mine.score, maxQuizScore)
                        : l10n.quizPoints(mine.score),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _open(context, period, replay: true),
                      icon: const Icon(Icons.replay),
                      label: Text(l10n.quizReplay),
                    ),
                  ),
                ] else if (mine != null) ...[
                  Text(l10n.quizUnfinished),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _open(context, period),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.quizResume),
                    ),
                  ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _play(context, period),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.quizPlay),
                    ),
                  ),
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => QuizRankingScreen(
                            backend: backend,
                            groupId: g.id,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.emoji_events_outlined),
                      label: Text(l10n.quizRanking),
                    ),
                    if (source == QuizSource.circle && g.isOwner(backend.uid))
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CircleQuestionsScreen(
                              backend: backend,
                              group: g,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.edit_note),
                        label: Text(l10n.quizCircleQuestions),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _play(BuildContext context, String period) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => PopupDialog(
        icon: Icons.quiz_outlined,
        color: SectionColors.groups,
        title: Text(l10n.quizTitle),
        content: Text(l10n.quizRules),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.quizStart),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _open(context, period);
  }

  Future<void> _open(
    BuildContext context,
    String period, {
    bool replay = false,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QuizPlayScreen(
        backend: backend,
        group: group,
        period: period,
        replay: replay,
      ),
    ),
  );
}

/// Réglages du quiz (créatrice) : rythme, source des questions, thème,
/// langue et niveau.
Future<void> showQuizSettings(
  BuildContext context,
  GroupBackend backend,
  Group g,
) async {
  final l10n = AppLocalizations.of(context);
  var rhythm = QuizRhythm.parse(g.quizRhythm);
  var level = QuizLevel.parse(g.quizLevel);
  var source = QuizSource.parse(g.quizSource);
  var themeName = g.quizTheme;
  final appLang = Localizations.localeOf(context).languageCode;
  var lang = quizLangs.contains(g.quizLang)
      ? g.quizLang
      : quizLangs.contains(appLang)
      ? appLang
      : 'fr';
  Widget radios<T>(
    T value,
    List<T> values,
    String Function(T) label,
    void Function(T) set, {
    String Function(T)? subtitle,
  }) => RadioGroup<T>(
    groupValue: value,
    onChanged: (v) {
      if (v != null) set(v);
    },
    child: Column(
      children: [
        for (final v in values)
          RadioListTile<T>(
            value: v,
            contentPadding: EdgeInsets.zero,
            title: Text(label(v)),
            subtitle: subtitle == null ? null : Text(subtitle(v)),
          ),
      ],
    ),
  );
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => PopupDialog(
        icon: Icons.tune,
        color: SectionColors.groups,
        title: Text(l10n.quizSettings),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.quizRhythm),
              radios(
                rhythm,
                QuizRhythm.values,
                (r) => rhythmLabel(l10n, r),
                (v) => setState(() => rhythm = v),
              ),
              Text(l10n.quizSourceTitle),
              radios(
                source,
                QuizSource.values,
                (s) => sourceLabel(l10n, s),
                (v) => setState(() => source = v),
                subtitle: (s) => switch (s) {
                  QuizSource.quran => l10n.quizSourceQuranText,
                  QuizSource.bank => l10n.quizSourceBankText,
                  QuizSource.circle => l10n.quizSourceCircleText,
                },
              ),
              if (source == QuizSource.bank) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: themeName,
                  decoration: InputDecoration(labelText: l10n.quizTheme),
                  items: [
                    for (final t in [
                      quizThemeAll,
                      for (final t in QuizTheme.values) t.name,
                    ])
                      DropdownMenuItem(
                        value: t,
                        child: Text(themeLabel(l10n, t)),
                      ),
                  ],
                  onChanged: (v) => setState(() => themeName = v ?? themeName),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: lang,
                  decoration: InputDecoration(labelText: l10n.quizLang),
                  items: [
                    for (final l in quizLangs)
                      DropdownMenuItem(value: l, child: Text(langLabel(l))),
                  ],
                  onChanged: (v) => setState(() => lang = v ?? lang),
                ),
                const SizedBox(height: 8),
              ],
              if (source != QuizSource.circle) ...[
                Text(l10n.quizLevel),
                radios(
                  level,
                  QuizLevel.values,
                  (l) => levelLabel(l10n, l),
                  (v) => setState(() => level = v),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ok),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await backend.setQuizSettings(g, (
      rhythm: rhythm,
      level: level,
      source: source,
      theme: themeName,
      lang: lang,
    ));
  } catch (e) {
    if (context.mounted) showGroupError(context, e);
  }
}

/// Une partie : 10 questions, 20 secondes chacune, la meilleure note compte.
/// Une partie quittée reprend où elle s'était arrêtée ; avec [replay], on
/// rejoue un quiz fini, et la note n'est enregistrée que si elle est meilleure.
class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({
    super.key,
    required this.backend,
    required this.group,
    required this.period,
    this.replay = false,
  });

  final GroupBackend backend;
  final Group group;
  final String period;
  final bool replay;

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

/// Questions d'une partie : automatiques (avec le texte du mushaf) ou
/// écrites (banque ou cercle).
class _Game {
  const _Game.auto(QuranText this.text, this.auto) : written = const [];
  const _Game.written(this.written) : text = null, auto = const [];

  final QuranText? text;
  final List<QuizQuestion> auto;
  final List<WrittenQuestion> written;

  int get length => text != null ? auto.length : written.length;
  int answerOf(int i) => text != null ? auto[i].answer : written[i].answer;
}

/// Pas assez de questions pour jouer : rien n'est compté.
class _NotEnough implements Exception {
  const _NotEnough();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  late final Future<_Game?> _ready = _prepare();
  var _index = 0;
  int? _chosen;
  var _revealed = false;
  var _score = 0;
  var _correct = 0;
  var _finished = false;
  DateTime _shownAt = DateTime.now();
  Timer? _timer;

  /// Temps accordé à la question affichée (moins de 20 s après une reprise).
  Duration _budget = _fullTime;

  /// Meilleure note avant cette partie, une fois un quiz rejoué enregistré.
  int? _best;

  /// Les questions sont affichées : l'avancement peut être enregistré.
  var _playing = false;
  late final AppLifecycleListener _lifecycle;

  static const _fullTime = Duration(seconds: secondsPerQuestion);

  String get _progressKey =>
      '${widget.backend.uid}/${widget.group.id}/${widget.period}';

  @override
  void initState() {
    super.initState();
    // L'app peut être fermée par le téléphone une fois en arrière-plan.
    _lifecycle = AppLifecycleListener(onHide: _saveLeft);
  }

  QuizSource get _source => QuizSource.parse(widget.group.quizSource);

  /// Commence ou reprend la partie ; faux si elle est déjà finie.
  Future<bool> _start() async {
    if (widget.replay) return true;
    final now = DateTime.now();
    final created = await widget.backend.startQuiz(
      widget.group,
      QuizScore(
        uid: widget.backend.uid,
        name: groupsStore.myName ?? '?',
        period: widget.period,
        week: weekKey(now),
        month: monthKey(now),
      ),
    );
    if (created) return true;
    final mine = await widget.backend
        .myQuizScore(widget.group.id, widget.period)
        .first;
    if (mine == null || mine.done) return false;
    if (groupsStore.quizProgress(_progressKey) case final p?) {
      _index = p.index;
      _score = p.score;
      _correct = p.correct;
      _budget = p.left;
    }
    return true;
  }

  /// Affiche la première question, ou la note si toutes les questions
  /// avaient déjà une réponse.
  _Game _begin(_Game game) {
    if (!mounted) return game;
    if (_index >= game.length) {
      _finished = true;
      unawaited(_finish());
    } else {
      _playing = true;
      _startTimer(game);
    }
    return game;
  }

  void _saveProgress(int index, Duration left) {
    if (widget.replay) return;
    groupsStore.setQuizProgress(_progressKey, (
      index: index,
      score: _score,
      correct: _correct,
      left: left,
    )).ignore();
  }

  /// Quitter pendant une question : elle reprendra avec le temps restant.
  void _saveLeft() {
    if (!_playing || _revealed || _finished) return;
    final left = _left;
    _saveProgress(_index, left.isNegative ? Duration.zero : left);
  }

  Future<void> _finish() async {
    try {
      if (widget.replay) {
        final mine = await widget.backend
            .myQuizScore(widget.group.id, widget.period)
            .first;
        if (mine == null) return;
        if (_score > mine.score) {
          await widget.backend.finishQuiz(
            widget.group,
            widget.period,
            _score,
            _correct,
          );
        }
        if (mounted) setState(() => _best = mine.score);
        return;
      }
      await widget.backend.finishQuiz(
        widget.group,
        widget.period,
        _score,
        _correct,
      );
      await groupsStore.setQuizProgress(_progressKey, null);
    } catch (e) {
      if (mounted) showGroupError(context, e);
    }
  }

  Future<_Game?> _prepare() async {
    final g = widget.group;
    if (_source != QuizSource.quran) return _prepareWritten();
    final riwaya = groupRiwaya(g);
    final text = await quranRepository.load(riwaya);
    await SuraNames.load();
    QuranDivisions? divisions;
    try {
      divisions = await QuranDivisions.load(riwaya, text);
    } catch (_) {}
    if (!await _start()) return null;
    final questions = generateQuiz(
      text,
      divisions,
      '${g.id}/${widget.period}/${g.quizLevel}/${g.riwaya}',
      QuizLevel.parse(g.quizLevel),
    );
    return _begin(_Game.auto(text, questions));
  }

  Future<_Game?> _prepareWritten() async {
    final g = widget.group;
    final lang = quizLangOf(g);
    final pool = _source == QuizSource.bank
        ? bankCandidates(
            await widget.backend.validatedBank(lang),
            theme: g.quizTheme,
            lang: lang,
            level: QuizLevel.parse(g.quizLevel),
          )
        : await widget.backend.loadCircleQuestions(g.id);
    if (pool.length < minWrittenQuestions) throw const _NotEnough();
    if (!await _start()) return null;
    final byId = {for (final q in pool) q.id: q};
    final setId = quizSetId(widget.period, _source, g.quizTheme, lang);
    final ids = await widget.backend.quizSet(
      g,
      setId,
      () => pickQuestionIds(byId.keys, '${g.id}/$setId'),
    );
    var questions = [for (final id in ids) ?byId[id]];
    // Questions figées supprimées depuis : on reprend la banque actuelle.
    if (questions.length < minWrittenQuestions) {
      questions = [
        for (final id in pickQuestionIds(byId.keys, '${g.id}/$setId'))
          byId[id]!,
      ];
    }
    return _begin(_Game.written(questions));
  }

  void _startTimer(_Game game) {
    _shownAt = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _revealed) return;
      if (_left <= Duration.zero) {
        _answer(game, null);
      } else {
        setState(() {});
      }
    });
  }

  Duration get _left => _budget - DateTime.now().difference(_shownAt);

  void _answer(_Game game, int? i) {
    if (_revealed) return;
    _timer?.cancel();
    final left = _left;
    final right = i == game.answerOf(_index);
    setState(() {
      _chosen = i;
      _revealed = true;
      _score += answerPoints(right, left.isNegative ? Duration.zero : left);
      if (right) _correct++;
    });
    _saveProgress(_index + 1, _fullTime);
  }

  void _next(_Game game) {
    if (_index + 1 >= game.length) {
      setState(() => _finished = true);
      unawaited(_finish());
      return;
    }
    setState(() {
      _index++;
      _chosen = null;
      _revealed = false;
      _budget = _fullTime;
    });
    _startTimer(game);
  }

  @override
  void dispose() {
    _saveLeft();
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.quiz, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizTitle)),
      body: FutureBuilder(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.error is _NotEnough) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _source == QuizSource.circle
                      ? l10n.quizNotEnoughCircle
                      : l10n.quizNotEnoughBank,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snap.hasError) {
            return Center(child: Text(l10n.groupsErrGeneric));
          }
          final game = snap.data;
          if (game == null) {
            return Center(child: Text(l10n.quizAlreadyPlayed));
          }
          if (_finished) return _result(context, game);
          if (game.text case final text?) {
            return _question(context, text, game);
          }
          return _written(context, game);
        },
      ),
    );
  }

  Widget _result(BuildContext context, _Game game) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.emoji_events,
              size: 64,
              color: SectionColors.groups,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.quizMyScore(_score, game.length * maxAnswerPoints),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.quizResult(_correct, game.length)),
            if (_best case final best?) ...[
              const SizedBox(height: 8),
              Text(
                best < _score ? l10n.quizImproved : l10n.quizBestKept(best),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.ok),
            ),
          ],
        ),
      ),
    );
  }

  String _prompt(AppLocalizations l10n, QuizQuestion q) => switch (q.kind) {
    QuestionKind.suraOfVerse => l10n.quizQSuraOfVerse,
    QuestionKind.nextVerse => l10n.quizQNextVerse,
    QuestionKind.verseCount => l10n.quizQVerseCount(suraName(q.sura!)),
    QuestionKind.nextSura => l10n.quizQNextSura(suraName(q.sura!)),
    QuestionKind.suraNumber => l10n.quizQSuraNumber(suraName(q.sura!)),
    QuestionKind.juzOfSura => l10n.quizQJuzOfSura(suraName(q.sura!)),
  };

  Widget _verseText(QuranText text, int index, {double size = 22}) {
    final v = text.allVerses[index];
    return Text(
      '${v.text}${v.endMarker}',
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: groupRiwaya(widget.group).fontFamily,
        fontSize: size,
        height: 1.9,
      ),
    );
  }

  /// En-tête commun : numéro, points, temps restant.
  List<Widget> _header(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final left = _revealed ? null : _left;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.quizQuestionN(_index + 1, count),
              style: theme.textTheme.titleSmall,
            ),
          ),
          Text(l10n.quizPoints(_score)),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: left == null
            ? 0
            : (left.inMilliseconds / (secondsPerQuestion * 1000)).clamp(
                0.0,
                1.0,
              ),
        minHeight: 6,
        borderRadius: BorderRadius.circular(3),
        color: SectionColors.groups,
      ),
      const SizedBox(height: 16),
    ];
  }

  /// Bonne réponse, mauvaise réponse ou temps écoulé.
  Widget _verdict(BuildContext context, int answer) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Text(
      _chosen == answer
          ? l10n.quizCorrect
          : _chosen == null
          ? l10n.quizTimeUp
          : l10n.quizWrong,
      style: theme.textTheme.titleMedium?.copyWith(
        color: _chosen == answer ? SectionColors.wird : Colors.red,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _nextButton(BuildContext context, _Game game) {
    final l10n = AppLocalizations.of(context);
    return FilledButton(
      onPressed: () => _next(game),
      child: Text(_index + 1 >= game.length ? l10n.quizFinish : l10n.quizNext),
    );
  }

  bool? _optionState(int i, int answer) => !_revealed
      ? null
      : i == answer
      ? true
      : _chosen == i
      ? false
      : null;

  /// Question écrite (banque ou cercle) : texte tel qu'il a été rédigé.
  Widget _written(BuildContext context, _Game game) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final q = game.written[_index];
    final circle = _source == QuizSource.circle;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._header(context, game.length),
        Text(
          q.text,
          textDirection: textDirectionOf(q.text),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        for (final (i, o) in q.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionTile(
              selected: _chosen == i,
              state: _optionState(i, q.answer),
              onTap: _revealed ? null : () => _answer(game, i),
              child: Text(
                o,
                textAlign: TextAlign.center,
                textDirection: textDirectionOf(o),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        if (_revealed) ...[
          const SizedBox(height: 8),
          _verdict(context, q.answer),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (q.reference.trim().isNotEmpty)
                      Text(
                        l10n.quizSourceRef(q.reference),
                        style: theme.textTheme.bodySmall,
                      ),
                    if (circle)
                      Text(
                        l10n.quizNotReviewed,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              ReportButton(
                kind: ReportKind.quiz,
                target: circle
                    ? 'circle:${widget.group.id}/${q.id}'
                    : 'bank:${q.id}',
                title: l10n.reportQuizTitle,
                riwaya: widget.group.riwaya,
                extra: {
                  'quiz': widget.period,
                  'group': widget.group.name,
                  'question': q.text,
                },
                onSent: circle
                    ? null
                    : () => widget.backend.flagBankQuestion(q.id).ignore(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _nextButton(context, game),
        ],
      ],
    );
  }

  Widget _question(BuildContext context, QuranText text, _Game game) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final q = game.auto[_index];
    final ref = text.allVerses[q.refVerse];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._header(context, game.length),
        Text(
          _prompt(l10n, q),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (q.verse case final v?) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _verseText(text, v),
            ),
          ),
        ],
        const SizedBox(height: 16),
        for (final (i, o) in q.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionTile(
              selected: _chosen == i,
              state: _optionState(i, q.answer),
              onTap: _revealed ? null : () => _answer(game, i),
              child: switch (o) {
                QuizOption(verse: final v?) => _verseText(text, v, size: 18),
                QuizOption(sura: final s?) => Text(
                  suraName(s),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                QuizOption(number: final n?) => Text(
                  '$n',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
        if (_revealed) ...[
          const SizedBox(height: 8),
          _verdict(context, q.answer),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.quizReference(suraName(ref.sura), ref.number),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              ReportButton(
                kind: ReportKind.quiz,
                target:
                    '${widget.group.riwaya}:${q.kind.name}:${ref.sura}:${ref.number}',
                title: l10n.reportQuizTitle,
                riwaya: widget.group.riwaya,
                extra: {'quiz': widget.period, 'group': widget.group.name},
              ),
            ],
          ),
          const SizedBox(height: 8),
          _nextButton(context, game),
        ],
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.selected,
    required this.state,
    required this.onTap,
    required this.child,
  });

  final bool selected;

  /// true : bonne réponse ; false : mauvaise réponse choisie.
  final bool? state;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (state) {
      true => SectionColors.wird,
      false => Colors.red,
      null => theme.colorScheme.outline,
    };
    return Material(
      color: state == null ? Colors.transparent : color.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color, width: state == null ? 1 : 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: child,
        ),
      ),
    );
  }
}

/// Classement du quiz dans le cercle : par note, pour la semaine ou le mois,
/// avec un trophée pour les trois premiers. Pas de classement entre cercles
/// (les cercles restent privés).
class QuizRankingScreen extends StatefulWidget {
  const QuizRankingScreen({
    super.key,
    required this.backend,
    required this.groupId,
  });

  final GroupBackend backend;
  final String groupId;

  @override
  State<QuizRankingScreen> createState() => _QuizRankingScreenState();
}

class _QuizRankingScreenState extends State<QuizRankingScreen> {
  var _month = false;

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.quiz, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizRanking)),
      body: StreamBuilder(
        stream: widget.backend.group(widget.groupId),
        builder: (context, gSnap) {
          final g = gSnap.data;
          if (g == null) return const SizedBox.shrink();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.quizWeek)),
                  ButtonSegment(value: true, label: Text(l10n.quizMonth)),
                ],
                selected: {_month},
                onSelectionChanged: (s) => setState(() => _month = s.first),
              ),
              const SizedBox(height: 16),
              StreamBuilder(
                stream: _month
                    ? widget.backend.quizScores(g.id, month: monthKey(now))
                    : widget.backend.quizScores(g.id, week: weekKey(now)),
                builder: (context, snap) {
                  final rows = quizRanking(snap.data ?? const [], g);
                  if (rows.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.quizNoScores,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final (i, row) in rows.indexed)
                        ListTile(
                          leading: SizedBox(
                            width: 36,
                            child: Center(
                              child:
                                  trophy(i) ??
                                  Text(
                                    '${i + 1}',
                                    style: theme.textTheme.titleMedium,
                                  ),
                            ),
                          ),
                          title: Text(
                            row.uid == widget.backend.uid
                                ? '${row.name} (${l10n.groupsYou})'
                                : row.name,
                          ),
                          trailing: Text(
                            l10n.quizPoints(row.score),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (QuizSource.parse(g.quizSource) == QuizSource.quran) ...[
                const SizedBox(height: 16),
                Text(l10n.quizSource, style: theme.textTheme.bodySmall),
              ],
            ],
          );
        },
      ),
    );
  }
}
