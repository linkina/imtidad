import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'hifz_quiz.dart';
import 'hifz_store.dart';

/// Quiz du jour : chaque réponse est notée, et une erreur entre dans le
/// journal jusqu'à être corrigée. Une fois fini, on peut en générer un
/// nouveau, autant de fois qu'on veut.
class HifzQuizScreen extends StatefulWidget {
  const HifzQuizScreen({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  State<HifzQuizScreen> createState() => _HifzQuizScreenState();
}

class _HifzQuizScreenState extends State<HifzQuizScreen> {
  late List<QuizQuestion> _quiz = _build();
  int _n = 0;
  int? _chosen;
  int _ok = 0;

  List<QuizQuestion> _build() =>
      buildQuiz(hifzStore, widget.riwaya, widget.text);

  Future<void> _choose(int i) async {
    if (_chosen != null) return;
    final q = _quiz[_n];
    final correct = i == q.answer;
    setState(() {
      _chosen = i;
      if (correct) _ok++;
    });
    await hifzStore.recordQuiz(widget.riwaya, q.index, correct: correct);
  }

  Future<void> _next() async {
    if (_n < _quiz.length - 1) {
      setState(() {
        _n++;
        _chosen = null;
      });
      return;
    }
    final l10n = AppLocalizations.of(context);
    await hifzStore.markQuizDone(widget.riwaya);
    if (!mounted) return;
    final again = await showDialog<bool>(
      context: context,
      builder: (context) => PopupDialog(
        icon: Icons.emoji_events,
        color: SectionColors.hifz,
        title: Text(l10n.hifzQuiz),
        content: Text(
          l10n.hifzQuizScore(_ok, _quiz.length),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.hifzQuizNew),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (again != true) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _quiz = _build();
      _n = 0;
      _chosen = null;
      _ok = 0;
    });
  }

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.quiz, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (_quiz.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.hifzQuiz)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.hifzQuizEmpty, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final q = _quiz[_n];
    final quran = TextStyle(
      fontFamily: widget.riwaya.fontFamily,
      fontSize: 22 * appSettings.quranScale,
      height: 1.9,
      color: theme.colorScheme.onSurface,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.hifzQuiz)),
      body: ListView(
        // Chaque question s'affiche depuis le haut.
        key: ObjectKey(q),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.hifzQuizProgress(_n + 1, _quiz.length),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (_n + 1) / _quiz.length,
              minHeight: 8,
              color: SectionColors.hifz,
              backgroundColor: SectionColors.hifz.withValues(alpha: 0.18),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            switch (q.kind) {
              QuizKind.complete => l10n.hifzQuizComplete,
              QuizKind.next => l10n.hifzQuizNext,
              QuizKind.sura => l10n.hifzQuizSura,
            },
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          // La question, encadrée et teintée, pour ne pas la confondre avec
          // les réponses en dessous.
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SectionColors.hifz.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SectionColors.hifz, width: 2.5),
            ),
            child: Text(
              q.prompt,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: quran.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          for (var i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _Option(
                text: q.options[i],
                style: q.kind == QuizKind.sura
                    ? theme.textTheme.titleMedium!
                    : quran.copyWith(fontSize: 20 * appSettings.quranScale),
                state: _chosen == null
                    ? null
                    : i == q.answer
                    ? true
                    : i == _chosen
                    ? false
                    : null,
                onTap: () => _choose(i),
              ),
            ),
          if (_chosen != null) ...[
            const SizedBox(height: 8),
            Text(
              _chosen == q.answer ? l10n.hifzCorrect : l10n.hifzWrong,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _next,
              style: FilledButton.styleFrom(
                backgroundColor: SectionColors.hifz,
                minimumSize: const Size(0, 50),
              ),
              child: Text(
                _n < _quiz.length - 1
                    ? l10n.hifzNextQuestion
                    : l10n.hifzSeeResult,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.text,
    required this.style,
    required this.state,
    required this.onTap,
  });

  final String text;
  final TextStyle style;

  /// true : bonne réponse, false : réponse choisie fausse.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (state) {
      true => StyleColors.accentDark,
      false => SectionColors.siyam,
      null => theme.colorScheme.outline,
    };
    return Material(
      color: state == null
          ? theme.cardTheme.color ?? theme.colorScheme.surfaceContainer
          : color.withValues(alpha: 0.15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color, width: state == null ? 1 : 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: style,
          ),
        ),
      ),
    );
  }
}
