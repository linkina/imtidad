import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../app/theme.dart';
import '../group_backend.dart';
import '../group_models.dart';
import '../groups_screen.dart' show showGroupError;
import 'quiz_models.dart';
import 'quiz_screen.dart';
import 'written_question.dart';

String problemText(AppLocalizations l10n, QuestionProblem p) => switch (p) {
  QuestionProblem.noText => l10n.quizErrNoText,
  QuestionProblem.tooLong => l10n.quizErrTooLong,
  QuestionProblem.options => l10n.quizErrOptions,
  QuestionProblem.duplicate => l10n.quizErrDuplicate,
  QuestionProblem.answer => l10n.quizErrAnswer,
  QuestionProblem.reference => l10n.quizErrReference,
};

/// Saisie d'une question. Banque ([bank]) : thème, niveau, langue et
/// référence obligatoire ; l'admin ([isAdmin]) peut la valider. Cercle :
/// question, réponses et référence facultative.
class QuestionEditorScreen extends StatefulWidget {
  const QuestionEditorScreen({
    super.key,
    required this.bank,
    this.initial,
    this.isAdmin = false,
    this.authorName = '',
  });

  final bool bank;
  final WrittenQuestion? initial;
  final bool isAdmin;
  final String authorName;

  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  late final _text = TextEditingController(text: widget.initial?.text);
  late final _reference = TextEditingController(
    text: widget.initial?.reference,
  );
  late final List<TextEditingController> _options = [
    for (final o in widget.initial?.options ?? const ['', '', ''])
      TextEditingController(text: o),
  ];
  late int _answer = widget.initial?.answer ?? 0;
  late QuizTheme _theme = widget.initial?.theme ?? QuizTheme.quran;
  late QuizLevel _level = widget.initial?.level ?? QuizLevel.beginner;
  String? _lang;
  late bool _validated = widget.initial?.validated ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = Localizations.localeOf(context).languageCode;
    _lang ??= quizLangs.contains(widget.initial?.lang)
        ? widget.initial!.lang
        : quizLangs.contains(app)
        ? app
        : 'fr';
  }

  @override
  void dispose() {
    for (final c in [_text, _reference, ..._options]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final init = widget.initial;
    final q = WrittenQuestion(
      id: init?.id ?? '',
      text: _text.text.trim(),
      options: [for (final o in _options) o.text.trim()],
      answer: _answer,
      reference: _reference.text.trim(),
      theme: _theme,
      level: _level,
      lang: widget.bank ? _lang! : '',
      status: widget.isAdmin && _validated
          ? QuestionStatus.validated
          : QuestionStatus.draft,
      authorUid: init?.authorUid ?? '',
      authorName: init?.authorName ?? widget.authorName,
    );
    final problem = q.check(needReference: widget.bank);
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problemText(l10n, problem))));
      return;
    }
    Navigator.pop(context, q);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? l10n.quizNewQuestion : l10n.quizEditQuestion,
        ),
        actions: [TextButton(onPressed: _save, child: Text(l10n.quizSave))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            color: SectionColors.groups.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: SectionColors.groups),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.quizEditorWarning)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            maxLength: maxQuestionText,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: l10n.quizQuestionLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.quizOptionsLabel, style: theme.textTheme.titleSmall),
          RadioGroup<int>(
            groupValue: _answer,
            onChanged: (v) => setState(() => _answer = v ?? _answer),
            child: Column(
              children: [
                for (final (i, c) in _options.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Radio<int>(value: i),
                        Expanded(
                          child: TextField(
                            controller: c,
                            maxLength: maxOptionText,
                            decoration: InputDecoration(
                              labelText: l10n.quizOptionN(i + 1),
                              helperText: i == _answer
                                  ? l10n.quizRightAnswer
                                  : null,
                              border: const OutlineInputBorder(),
                              counterText: '',
                            ),
                          ),
                        ),
                        if (_options.length > minOptions)
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: l10n.quizDelete,
                            onPressed: () => setState(() {
                              _options.removeAt(i).dispose();
                              if (_answer >= _options.length) {
                                _answer = _options.length - 1;
                              } else if (_answer > i) {
                                _answer--;
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_options.length < maxOptions)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _options.add(TextEditingController())),
                icon: const Icon(Icons.add),
                label: Text(l10n.quizAddOption),
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _reference,
            maxLength: maxReferenceText,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: widget.bank
                  ? l10n.quizReferenceLabel
                  : l10n.quizReferenceOptional,
              helperText: l10n.quizReferenceHelp,
              border: const OutlineInputBorder(),
            ),
          ),
          if (widget.bank) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<QuizTheme>(
              initialValue: _theme,
              decoration: InputDecoration(
                labelText: l10n.quizTheme,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final t in QuizTheme.values)
                  DropdownMenuItem(
                    value: t,
                    child: Text(themeLabel(l10n, t.name)),
                  ),
              ],
              onChanged: (v) => setState(() => _theme = v ?? _theme),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<QuizLevel>(
              initialValue: _level,
              decoration: InputDecoration(
                labelText: l10n.quizLevel,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final l in QuizLevel.values)
                  DropdownMenuItem(value: l, child: Text(levelLabel(l10n, l))),
              ],
              onChanged: (v) => setState(() => _level = v ?? _level),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _lang,
              decoration: InputDecoration(
                labelText: l10n.quizLang,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final l in quizLangs)
                  DropdownMenuItem(value: l, child: Text(langLabel(l))),
              ],
              onChanged: (v) => setState(() => _lang = v ?? _lang),
            ),
            const SizedBox(height: 8),
            if (widget.isAdmin)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _validated,
                onChanged: (v) => setState(() => _validated = v),
                title: Text(l10n.quizValidated),
                subtitle: Text(l10n.quizValidatedText),
              )
            else
              Text(l10n.quizDraftText, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Questions écrites par la créatrice pour son cercle.
class CircleQuestionsScreen extends StatelessWidget {
  const CircleQuestionsScreen({
    super.key,
    required this.backend,
    required this.group,
  });

  final GroupBackend backend;
  final Group group;

  Future<void> _edit(BuildContext context, [WrittenQuestion? q]) async {
    final result = await Navigator.of(context).push<WrittenQuestion>(
      MaterialPageRoute(
        builder: (_) => QuestionEditorScreen(bank: false, initial: q),
      ),
    );
    if (result == null || !context.mounted) return;
    try {
      await backend.saveCircleQuestion(group, result);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizCircleQuestions)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.quizNewQuestion),
      ),
      body: StreamBuilder(
        stream: backend.circleQuestions(group.id),
        builder: (context, snap) {
          final list = snap.data ?? const <WrittenQuestion>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Text(l10n.quizCircleQuestionsText(minWrittenQuestions)),
              const SizedBox(height: 8),
              Text(
                l10n.quizCircleCount(list.length),
                style: theme.textTheme.titleSmall,
              ),
              for (final q in list)
                _QuestionTile(
                  q: q,
                  onTap: () => _edit(context, q),
                  onDelete: () => backend.deleteCircleQuestion(group, q.id),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({
    required this.q,
    required this.onTap,
    this.onDelete,
    this.subtitle,
    this.leading,
  });

  final WrittenQuestion q;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final String? subtitle;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: leading,
      title: Text(
        q.text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textDirection: textDirectionOf(q.text),
      ),
      subtitle: Text(
        subtitle ?? q.options[q.answer],
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: onTap,
      trailing: onDelete == null
          ? null
          : IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.quizDelete,
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: Text(l10n.quizDeleteQuestion),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(l10n.quizDelete),
                      ),
                    ],
                  ),
                );
                if (ok == true) onDelete!();
              },
            ),
    );
  }
}

/// Banque de questions des quiz : l'admin et les testeurs écrivent, l'admin
/// valide. Seules les questions validées sont jouées dans les cercles.
class QuestionBankScreen extends StatefulWidget {
  const QuestionBankScreen({
    super.key,
    required this.backend,
    required this.isAdmin,
    required this.authorName,
  });

  final GroupBackend backend;
  final bool isAdmin;
  final String authorName;

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  /// null : toutes ; sinon le statut affiché.
  QuestionStatus? _status;
  String _theme = quizThemeAll;

  bool _canEdit(WrittenQuestion q) =>
      widget.isAdmin || (q.authorUid == widget.backend.uid && !q.validated);

  Future<void> _edit([WrittenQuestion? q]) async {
    final result = await Navigator.of(context).push<WrittenQuestion>(
      MaterialPageRoute(
        builder: (_) => QuestionEditorScreen(
          bank: true,
          initial: q,
          isAdmin: widget.isAdmin,
          authorName: widget.authorName,
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      await widget.backend.saveBankQuestion(result);
    } catch (e) {
      if (mounted) showGroupError(context, e);
    }
  }

  Future<void> _show(WrittenQuestion q) => showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(q.text, textDirection: textDirectionOf(q.text)),
              const SizedBox(height: 8),
              for (final (i, o) in q.options.indexed)
                Text(
                  '${i == q.answer ? '✓' : '•'} $o',
                  textDirection: textDirectionOf(o),
                ),
              const SizedBox(height: 8),
              Text(l10n.quizSourceRef(q.reference)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.ok),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizBankTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _edit,
        icon: const Icon(Icons.add),
        label: Text(l10n.quizNewQuestion),
      ),
      body: StreamBuilder(
        stream: widget.backend.bankQuestions(all: true),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text(l10n.groupsErrGeneric));
          }
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = [
            for (final q in all)
              if ((_status == null || q.status == _status) &&
                  (_theme == quizThemeAll || q.theme.name == _theme))
                q,
          ];
          final drafts = all.where((q) => !q.validated).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Text(l10n.quizBankText),
              const SizedBox(height: 12),
              SegmentedButton<QuestionStatus?>(
                segments: [
                  ButtonSegment(value: null, label: Text(l10n.quizAll)),
                  ButtonSegment(
                    value: QuestionStatus.draft,
                    label: Text(l10n.quizDrafts(drafts)),
                  ),
                  ButtonSegment(
                    value: QuestionStatus.validated,
                    label: Text(l10n.quizValidatedList),
                  ),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() => _status = s.first),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _theme,
                decoration: InputDecoration(
                  labelText: l10n.quizTheme,
                  border: const OutlineInputBorder(),
                ),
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
                onChanged: (v) => setState(() => _theme = v ?? _theme),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.quizCircleCount(list.length),
                style: theme.textTheme.titleSmall,
              ),
              for (final q in list)
                _QuestionTile(
                  q: q,
                  leading: Icon(
                    q.reported
                        ? Icons.flag
                        : q.validated
                        ? Icons.verified
                        : Icons.edit_note,
                    color: q.reported
                        ? Colors.red
                        : q.validated
                        ? SectionColors.wird
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  subtitle: [
                    themeLabel(l10n, q.theme.name),
                    levelLabel(l10n, q.level),
                    langLabel(q.lang),
                    if (q.authorName.isNotEmpty) q.authorName,
                    if (q.reported) l10n.quizReported,
                  ].join(' · '),
                  onTap: () => _canEdit(q) ? _edit(q) : _show(q),
                  onDelete: _canEdit(q)
                      ? () => widget.backend.deleteBankQuestion(q.id)
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
