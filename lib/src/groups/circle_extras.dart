import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../audio/tasmi3_screen.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../reader/mushaf_reader_screen.dart';
import 'group_backend.dart';
import 'group_models.dart';
import 'groups_screen.dart' show groupRiwaya, groupDayText, showGroupError;
import 'quiz/quiz_models.dart';
import 'quiz/quiz_screen.dart' show trophy;

/// Part de mots récités sans faute pour valider le hifz du cercle (comme
/// « bien su » dans le Hifz).
const circleHifzThreshold = 0.95;

/// Le verset de la semaine reste affiché aux membres 7 jours.
const weekVerseDays = 7;

/// Texte officiel du cercle et noms des sourates.
Future<QuranText> _loadText(Group g) async {
  final text = await quranRepository.load(groupRiwaya(g));
  await SuraNames.load();
  return text;
}

/// Choix d'une sourate (et d'un verset si [withVerse]) dans le texte
/// officiel du cercle. Renvoie (sourate, verset) ou null.
Future<(int, int)?> pickSuraVerse(
  BuildContext context,
  Group g, {
  required bool withVerse,
  required String title,
  int sura = 1,
  int verse = 1,
}) async {
  final QuranText text;
  try {
    text = await _loadText(g);
  } catch (e) {
    if (context.mounted) showGroupError(context, e);
    return null;
  }
  if (!context.mounted) return null;
  final l10n = AppLocalizations.of(context);
  var s = sura.clamp(1, text.suras.length);
  var v = verse;
  return showDialog<(int, int)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final count = text.suras[s - 1].verses.length;
        v = v.clamp(1, count);
        final shown = text.allVerses[text.indexOf(s, v)];
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: s,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.circleSura),
                  items: [
                    for (var i = 1; i <= text.suras.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text('$i. ${suraName(i)}'),
                      ),
                  ],
                  onChanged: (x) => setState(() {
                    s = x ?? s;
                    v = 1;
                  }),
                ),
                if (withVerse) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: ValueKey(s),
                    initialValue: v,
                    decoration: InputDecoration(labelText: l10n.circleVerse),
                    items: [
                      for (var i = 1; i <= count; i++)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (x) => setState(() => v = x ?? v),
                  ),
                  const SizedBox(height: 12),
                  _VerseText(g, shown, size: 20),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (s, v)),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    ),
  );
}

class _VerseText extends StatelessWidget {
  const _VerseText(this.group, this.verse, {this.size = 24});

  final Group group;
  final Verse verse;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    '${verse.text}${verse.endMarker}',
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontFamily: groupRiwaya(group).fontFamily,
      fontSize: size,
      height: 1.9,
    ),
  );
}

/// Le verset de la semaine est-il encore affiché aux membres ?
bool weekVerseShown(Group g, DateTime today) =>
    g.weekSura > 0 &&
    g.weekDay != null &&
    daysBetween(g.weekDay!, today) < weekVerseDays;

/// Verset de la semaine, tiré du texte officiel, en haut du cercle.
class WeekVerseCard extends StatefulWidget {
  const WeekVerseCard({
    super.key,
    required this.backend,
    required this.group,
    required this.today,
  });

  final GroupBackend backend;
  final Group group;
  final DateTime today;

  @override
  State<WeekVerseCard> createState() => _WeekVerseCardState();
}

class _WeekVerseCardState extends State<WeekVerseCard> {
  Future<QuranText>? _text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = widget.group;
    final owner = g.isOwner(widget.backend.uid);
    final shown = weekVerseShown(g, widget.today);
    if (!shown && !owner) return const SizedBox.shrink();
    if (!shown) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: OutlinedButton.icon(
          onPressed: () => _choose(context),
          icon: const Icon(Icons.format_quote),
          label: Text(l10n.circleWeekVerseChoose),
        ),
      );
    }
    _text ??= _loadText(g);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        color: SectionColors.groups.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
          child: FutureBuilder(
            future: _text,
            builder: (context, snap) {
              final text = snap.data;
              final valid =
                  text != null &&
                  g.weekSura <= text.suras.length &&
                  g.weekAyah >= 1 &&
                  g.weekAyah <= text.suras[g.weekSura - 1].verses.length;
              final index = valid ? text.indexOf(g.weekSura, g.weekAyah) : null;
              final verse = index == null ? null : text!.allVerses[index];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.format_quote,
                        color: SectionColors.groups,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.circleWeekVerse,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (owner)
                        IconButton(
                          tooltip: l10n.circleWeekVerseChoose,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _choose(context),
                        ),
                    ],
                  ),
                  if (verse == null)
                    const SizedBox(
                      height: 60,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MushafReaderScreen(
                            riwaya: groupRiwaya(g),
                            mode: ReaderMode.free,
                            initialVerseIndex: index,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: _VerseText(g, verse),
                      ),
                    ),
                    Text(
                      l10n.quizReference(suraName(verse.sura), verse.number),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final g = widget.group;
    final r = await pickSuraVerse(
      context,
      g,
      withVerse: true,
      title: l10n.circleWeekVerseChoose,
      sura: g.weekSura > 0 ? g.weekSura : 1,
      verse: g.weekAyah > 0 ? g.weekAyah : 1,
    );
    if (r == null || !context.mounted) return;
    try {
      await widget.backend.setWeekVerse(g, r.$1, r.$2, widget.today);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
    }
  }
}

/// Hifz du cercle : une sourate à mémoriser ensemble, validée par chacun
/// avec le tasmi3 suivi en direct.
class CircleHifzCard extends StatelessWidget {
  const CircleHifzCard({
    super.key,
    required this.backend,
    required this.group,
    required this.members,
  });

  final GroupBackend backend;
  final Group group;
  final List<Member> members;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = group;
    final owner = g.isOwner(backend.uid);
    final sura = g.hifzSura;
    if (sura <= 0 && !owner) return const SizedBox.shrink();
    final done = [
      for (final m in members)
        if (m.hifzDone.contains(sura)) m,
    ];
    final mine = done.any((m) => m.uid == backend.uid);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  color: SectionColors.hifz,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.circleHifz,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (owner)
                  IconButton(
                    tooltip: l10n.circleHifzChoose,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _choose(context),
                  ),
              ],
            ),
            if (sura <= 0)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  l10n.circleHifzNone,
                  style: theme.textTheme.bodySmall,
                ),
              )
            else ...[
              FutureBuilder(
                future: SuraNames.load(),
                builder: (context, _) => Text(
                  l10n.circleHifzSura(suraName(sura)),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.circleHifzCount(done.length, members.length),
                style: theme.textTheme.bodySmall,
              ),
              if (done.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in done)
                      Chip(
                        avatar: const Icon(
                          Icons.check_circle,
                          size: 18,
                          color: SectionColors.wird,
                        ),
                        label: Text(m.name),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: mine
                    ? Text(
                        l10n.circleHifzMine,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: SectionColors.wird,
                        ),
                      )
                    : SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SectionColors.hifz,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _recite(context),
                          icon: const Icon(Icons.mic),
                          label: Text(l10n.circleHifzRecite),
                        ),
                      ),
              ),
              if (!mine)
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: Text(
                    l10n.circleHifzHow,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final r = await pickSuraVerse(
      context,
      group,
      withVerse: false,
      title: l10n.circleHifzChoose,
      sura: group.hifzSura > 0 ? group.hifzSura : 114,
    );
    if (r == null || !context.mounted) return;
    try {
      await backend.setCircleHifz(group, r.$1);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
    }
  }

  Future<void> _recite(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final QuranText text;
    try {
      text = await _loadText(group);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
      return;
    }
    if (!context.mounted) return;
    final s = group.hifzSura;
    final first = text.indexOf(s, 1);
    final count = text.suras[s - 1].verses.length;
    double? score;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Tasmi3Screen(
          riwaya: groupRiwaya(group),
          text: text,
          indexes: [for (var i = first; i < first + count; i++) i],
          onLiveScore: (x) => score = x,
        ),
      ),
    );
    final x = score;
    if (x == null) return;
    if (x >= circleHifzThreshold) {
      try {
        await backend.setHifzDone(group, s);
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.circleHifzValidated)),
        );
      } catch (e) {
        if (context.mounted) showGroupError(context, e);
      }
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.circleHifzNotYet((x * 100).floor()))),
      );
    }
  }
}

// ---- Récap de la semaine ----

/// Chiffres de la semaine (lundi → dimanche) pour le cercle.
typedef WeekRecap = ({
  /// Jours de khatma de la semaine (déjà commencés).
  int days,

  /// Jours où tout le cercle a lu.
  int allRead,

  /// Jours que j'ai lus.
  int mine,

  /// Portions lues par l'ensemble des membres.
  int portions,
});

WeekRecap weekRecap(
  Group g,
  Iterable<Member> members,
  String me,
  DateTime today,
) {
  final list = members.where((m) => g.memberUids.contains(m.uid)).toList();
  if (g.legacy || g.startDay == null) {
    return (days: 0, allRead: 0, mine: 0, portions: 0);
  }
  final monday = weekStart(today);
  var days = 0, allRead = 0, mine = 0, portions = 0;
  for (var i = 0; i < 7; i++) {
    final d = DateTime(monday.year, monday.month, monday.day + i);
    if (d.isAfter(today)) break;
    final day = g.dayOn(d);
    if (day < 1 || day > g.totalDays) continue;
    days++;
    final readers = list.where((m) => m.hasRead(g.round, day)).toList();
    portions += readers.length;
    if (list.isNotEmpty && readers.length == list.length) allRead++;
    if (readers.any((m) => m.uid == me)) mine++;
  }
  return (days: days, allRead: allRead, mine: mine, portions: portions);
}

/// Récap de la semaine du cercle : lecture, quiz, hifz.
class WeekRecapScreen extends StatelessWidget {
  const WeekRecapScreen({
    super.key,
    required this.backend,
    required this.groupId,
  });

  final GroupBackend backend;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = weekStart(today);
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.circleRecap)),
      body: StreamBuilder(
        stream: backend.group(groupId),
        builder: (context, gSnap) {
          final g = gSnap.data;
          if (g == null) return const SizedBox.shrink();
          return StreamBuilder(
            stream: backend.members(g.id),
            builder: (context, mSnap) {
              final members = [
                for (final m in mSnap.data ?? const <Member>[])
                  if (g.memberUids.contains(m.uid)) m,
              ];
              final r = weekRecap(g, members, backend.uid, today);
              Widget stat(IconData icon, String label, Color color) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: color),
                title: Text(label),
              );
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    l10n.circleRecapWeek(
                      groupDayText(context, monday),
                      groupDayText(context, sunday),
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.circleRecapReading,
                    style: theme.textTheme.titleSmall,
                  ),
                  if (r.days == 0)
                    Text(l10n.circleRecapNoDays)
                  else ...[
                    stat(
                      Icons.groups_outlined,
                      l10n.circleRecapAllRead(r.allRead, r.days),
                      SectionColors.groups,
                    ),
                    stat(
                      Icons.person_outline,
                      l10n.circleRecapMine(r.mine, r.days),
                      SectionColors.wird,
                    ),
                    stat(
                      Icons.menu_book_outlined,
                      l10n.circleRecapPortions(r.portions),
                      SectionColors.wird,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(l10n.quizTitle, style: theme.textTheme.titleSmall),
                  StreamBuilder(
                    stream: backend.quizScores(g.id, week: weekKey(today)),
                    builder: (context, snap) {
                      final rows = quizRanking(snap.data ?? const [], g);
                      if (rows.isEmpty) return Text(l10n.quizNoScores);
                      return Column(
                        children: [
                          for (final (i, row) in rows.take(3).indexed)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: trophy(i),
                              title: Text(row.name),
                              trailing: Text(l10n.quizPoints(row.score)),
                            ),
                        ],
                      );
                    },
                  ),
                  if (g.hifzSura > 0) ...[
                    const SizedBox(height: 8),
                    Text(l10n.circleHifz, style: theme.textTheme.titleSmall),
                    FutureBuilder(
                      future: SuraNames.load(),
                      builder: (context, _) => stat(
                        Icons.psychology_outlined,
                        l10n.circleRecapHifz(
                          suraName(g.hifzSura),
                          members
                              .where((m) => m.hifzDone.contains(g.hifzSura))
                              .length,
                          members.length,
                        ),
                        SectionColors.hifz,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(l10n.circleBadges, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  CircleBadges(backend: backend, group: g, members: members),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// ---- Insignes du cercle ----

/// Semaines complètes de la khatma en cours : 7 jours de suite (jours 1 à
/// 7, 8 à 14…) où tous les membres actuels ont lu.
int fullWeeks(Group g, Iterable<Member> members, DateTime today) {
  final list = members.where((m) => g.memberUids.contains(m.uid)).toList();
  if (g.legacy || list.isEmpty) return 0;
  // Jours passés, ou tous si la khatma est finie.
  final last = g.finishedOn(today)
      ? g.totalDays
      : (g.dayOn(today) - 1).clamp(0, g.totalDays);
  var n = 0;
  for (var start = 1; start + 6 <= last; start += 7) {
    var ok = true;
    for (var d = start; d < start + 7 && ok; d++) {
      ok = list.every((m) => m.hasRead(g.round, d));
    }
    if (ok) n++;
  }
  return n;
}

enum BadgeKind { khatma, week, quiz }

typedef CircleBadge = ({BadgeKind kind, int goal, bool earned});

const _khatmaGoals = [1, 3, 10];
const _weekGoals = [1, 4];
const _quizGoals = [10, 50, 100];

/// Insignes : khatmas finies ensemble, semaines complètes, quiz joués par
/// le cercle.
List<CircleBadge> circleBadges({
  required int khatmas,
  required int weeks,
  required int quizzes,
}) => [
  for (final n in _khatmaGoals)
    (kind: BadgeKind.khatma, goal: n, earned: khatmas >= n),
  for (final n in _weekGoals)
    (kind: BadgeKind.week, goal: n, earned: weeks >= n),
  for (final n in _quizGoals)
    (kind: BadgeKind.quiz, goal: n, earned: quizzes >= n),
];

class CircleBadges extends StatelessWidget {
  const CircleBadges({
    super.key,
    required this.backend,
    required this.group,
    required this.members,
  });

  final GroupBackend backend;
  final Group group;
  final List<Member> members;

  static IconData icon(BadgeKind k) => switch (k) {
    BadgeKind.khatma => Icons.auto_stories,
    BadgeKind.week => Icons.calendar_month,
    BadgeKind.quiz => Icons.quiz,
  };

  static Color color(BadgeKind k) => switch (k) {
    BadgeKind.khatma => SectionColors.wird,
    BadgeKind.week => SectionColors.groups,
    BadgeKind.quiz => const Color(0xFFD4A017),
  };

  static String label(AppLocalizations l10n, CircleBadge b) => switch (b.kind) {
    BadgeKind.khatma => l10n.circleBadgeKhatma(b.goal),
    BadgeKind.week => l10n.circleBadgeWeek(b.goal),
    BadgeKind.quiz => l10n.circleBadgeQuiz(b.goal),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return StreamBuilder(
      stream: backend.quizScores(group.id),
      builder: (context, snap) {
        final badges = circleBadges(
          khatmas: group.completedKhatmas,
          weeks: fullWeeks(group, members, today),
          quizzes: (snap.data ?? const <QuizScore>[]).length,
        );
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in badges)
              Tooltip(
                message: label(l10n, b),
                child: Container(
                  width: 100,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: b.earned
                        ? color(b.kind).withValues(alpha: 0.15)
                        : theme.colorScheme.surfaceContainerHighest,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        b.earned ? icon(b.kind) : Icons.lock_outline,
                        color: b.earned
                            ? color(b.kind)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label(l10n, b),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Carte « Récap et insignes » dans l'écran du cercle. Le dimanche, le
/// récap de la semaine est mis en avant.
class RecapCard extends StatelessWidget {
  const RecapCard({
    super.key,
    required this.backend,
    required this.group,
    required this.members,
    required this.today,
  });

  final GroupBackend backend;
  final Group group;
  final List<Member> members;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sunday = today.weekday == DateTime.sunday;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.circleBadges,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            CircleBadges(backend: backend, group: group, members: members),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: sunday
                  ? FilledButton.icon(
                      onPressed: () => _open(context),
                      icon: const Icon(Icons.summarize_outlined),
                      label: Text(l10n.circleRecapReady),
                    )
                  : OutlinedButton.icon(
                      onPressed: () => _open(context),
                      icon: const Icon(Icons.summarize_outlined),
                      label: Text(l10n.circleRecap),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => WeekRecapScreen(backend: backend, groupId: group.id),
    ),
  );
}
