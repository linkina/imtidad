import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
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
import 'quiz_models.dart';

String rhythmLabel(AppLocalizations l10n, QuizRhythm r) =>
    r == QuizRhythm.daily ? l10n.quizDaily : l10n.quizWeekly;

String levelLabel(AppLocalizations l10n, QuizLevel l) => switch (l) {
  QuizLevel.beginner => l10n.quizLevelBeginner,
  QuizLevel.medium => l10n.quizLevelMedium,
  QuizLevel.advanced => l10n.quizLevelAdvanced,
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
                    levelLabel(l10n, QuizLevel.parse(g.quizLevel)),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (snap.connectionState == ConnectionState.waiting &&
                    !snap.hasData)
                  const SizedBox(height: 40)
                else if (mine != null)
                  Text(
                    l10n.quizMyScore(mine.score, maxQuizScore),
                    style: theme.textTheme.titleMedium,
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _play(context, period),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.quizPlay),
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            QuizRankingScreen(backend: backend, groupId: g.id),
                      ),
                    ),
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: Text(l10n.quizRanking),
                  ),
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
      builder: (context) => AlertDialog(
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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            QuizPlayScreen(backend: backend, group: group, period: period),
      ),
    );
  }
}

/// Réglages du quiz (créatrice) : rythme et niveau.
Future<void> showQuizSettings(
  BuildContext context,
  GroupBackend backend,
  Group g,
) async {
  final l10n = AppLocalizations.of(context);
  var rhythm = QuizRhythm.parse(g.quizRhythm);
  var level = QuizLevel.parse(g.quizLevel);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(l10n.quizSettings),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.quizRhythm),
              RadioGroup<QuizRhythm>(
                groupValue: rhythm,
                onChanged: (v) => setState(() => rhythm = v ?? rhythm),
                child: Column(
                  children: [
                    for (final r in QuizRhythm.values)
                      RadioListTile(
                        value: r,
                        contentPadding: EdgeInsets.zero,
                        title: Text(rhythmLabel(l10n, r)),
                      ),
                  ],
                ),
              ),
              Text(l10n.quizLevel),
              RadioGroup<QuizLevel>(
                groupValue: level,
                onChanged: (v) => setState(() => level = v ?? level),
                child: Column(
                  children: [
                    for (final l in QuizLevel.values)
                      RadioListTile(
                        value: l,
                        contentPadding: EdgeInsets.zero,
                        title: Text(levelLabel(l10n, l)),
                      ),
                  ],
                ),
              ),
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
    await backend.setQuizSettings(g, rhythm, level);
  } catch (e) {
    if (context.mounted) showGroupError(context, e);
  }
}

/// Une partie : 10 questions, 20 secondes chacune, un seul essai.
class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({
    super.key,
    required this.backend,
    required this.group,
    required this.period,
  });

  final GroupBackend backend;
  final Group group;
  final String period;

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  late final Future<(QuranText, List<QuizQuestion>)?> _ready = _prepare();
  var _index = 0;
  int? _chosen;
  var _revealed = false;
  var _score = 0;
  var _correct = 0;
  var _finished = false;
  DateTime _shownAt = DateTime.now();

  /// Temps restant au moment de la réponse.
  Duration _answeredLeft = Duration.zero;
  Timer? _timer;

  Future<(QuranText, List<QuizQuestion>)?> _prepare() async {
    final g = widget.group;
    final riwaya = groupRiwaya(g);
    final text = await quranRepository.load(riwaya);
    await SuraNames.load();
    QuranDivisions? divisions;
    try {
      divisions = await QuranDivisions.load(riwaya, text);
    } catch (_) {}
    final now = DateTime.now();
    final me = groupsStore.myName ?? '?';
    final started = await widget.backend.startQuiz(
      g,
      QuizScore(
        uid: widget.backend.uid,
        name: me,
        period: widget.period,
        week: weekKey(now),
        month: monthKey(now),
      ),
    );
    if (!started) return null;
    final questions = generateQuiz(
      text,
      divisions,
      '${g.id}/${widget.period}/${g.quizLevel}/${g.riwaya}',
      QuizLevel.parse(g.quizLevel),
    );
    _startTimer();
    return (text, questions);
  }

  void _startTimer() {
    _shownAt = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _revealed) return;
      if (_left <= Duration.zero) {
        _answer(null);
      } else {
        setState(() {});
      }
    });
  }

  Duration get _left =>
      const Duration(seconds: secondsPerQuestion) -
      DateTime.now().difference(_shownAt);

  void _answer(int? i) {
    if (_revealed) return;
    _timer?.cancel();
    final left = _left;
    _answeredLeft = left.isNegative ? Duration.zero : left;
    setState(() {
      _chosen = i;
      _revealed = true;
    });
  }

  Future<void> _next(List<QuizQuestion> qs) async {
    final q = qs[_index];
    final right = _chosen == q.answer;
    _score += answerPoints(right, _answeredLeft);
    if (right) _correct++;
    if (_index + 1 >= qs.length) {
      setState(() => _finished = true);
      try {
        await widget.backend.finishQuiz(
          widget.group,
          widget.period,
          _score,
          _correct,
        );
      } catch (e) {
        if (mounted) showGroupError(context, e);
      }
      return;
    }
    setState(() {
      _index++;
      _chosen = null;
      _revealed = false;
    });
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizTitle)),
      body: FutureBuilder(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text(l10n.groupsErrGeneric));
          }
          final data = snap.data;
          if (data == null) {
            return Center(child: Text(l10n.quizAlreadyPlayed));
          }
          final (text, qs) = data;
          if (_finished) return _result(context);
          return _question(context, text, qs);
        },
      ),
    );
  }

  Widget _result(BuildContext context) {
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
              l10n.quizMyScore(_score, maxQuizScore),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.quizResult(_correct, questionsPerQuiz)),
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

  Widget _question(
    BuildContext context,
    QuranText text,
    List<QuizQuestion> qs,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final q = qs[_index];
    final left = _revealed ? null : _left;
    final ref = text.allVerses[q.refVerse];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.quizQuestionN(_index + 1, qs.length),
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
              state: !_revealed
                  ? null
                  : i == q.answer
                  ? true
                  : _chosen == i
                  ? false
                  : null,
              onTap: _revealed ? null : () => _answer(i),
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
          Text(
            _chosen == q.answer
                ? l10n.quizCorrect
                : _chosen == null
                ? l10n.quizTimeUp
                : l10n.quizWrong,
            style: theme.textTheme.titleMedium?.copyWith(
              color: _chosen == q.answer ? SectionColors.wird : Colors.red,
              fontWeight: FontWeight.bold,
            ),
          ),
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
          FilledButton(
            onPressed: () => _next(qs),
            child: Text(
              _index + 1 >= qs.length ? l10n.quizFinish : l10n.quizNext,
            ),
          ),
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
  Widget build(BuildContext context) {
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
              const SizedBox(height: 16),
              Text(l10n.quizSource, style: theme.textTheme.bodySmall),
            ],
          );
        },
      ),
    );
  }
}
