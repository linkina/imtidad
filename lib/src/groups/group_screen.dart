import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reports/reports.dart';
import '../wird/wird_store.dart';
import 'circle_extras.dart';
import 'group_backend.dart';
import 'group_models.dart';
import 'groups_screen.dart';
import 'groups_store.dart';
import 'quiz/quiz_screen.dart';

/// Un cercle : portion du jour, retards, membres, réglages.
class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.backend, required this.groupId});

  final GroupBackend backend;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder(
      stream: backend.group(groupId),
      builder: (context, snap) {
        final g = snap.data;
        if (g == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.groupsRemoved,
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(g.name),
            actions: [
              IconButton(
                tooltip: l10n.groupsCode,
                icon: const Icon(Icons.person_add_alt_1),
                onPressed: () => showInvite(context, g),
              ),
              _Menu(backend: backend, group: g),
            ],
          ),
          body: StreamBuilder(
            stream: backend.members(g.id),
            builder: (context, membersSnap) {
              final members = membersSnap.data;
              if (members == null) {
                return const Center(child: CircularProgressIndicator());
              }
              // Le jour change à minuit : on rafraîchit chaque minute.
              return _Tick(
                builder: (context, now) {
                  final today = DateTime(now.year, now.month, now.day);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    groupsStore.updatePending(
                      g,
                      pendingFor(g, members, backend.uid, today),
                    );
                    if (g.legacy && g.isOwner(backend.uid)) {
                      _convert(backend, g, today);
                    }
                  });
                  return _Body(
                    backend: backend,
                    group: g,
                    members: members,
                    today: today,
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

final _converting = <String>{};

/// Ancien cercle (parts réparties) : la créatrice le passe à la khatma
/// ensemble dès qu'elle l'ouvre, avec un rythme proche de l'ancien
/// découpage et un début aujourd'hui (choix de Sarah : conversion
/// automatique).
Future<void> _convert(GroupBackend backend, Group g, DateTime today) async {
  if (!_converting.add(g.id)) return;
  try {
    final pace = legacyPace(g);
    final text = await quranRepository.load(groupRiwaya(g));
    await backend.convert(g, pace, unitsIn(pace.unit, text.pageCount), today);
  } catch (e) {
    debugPrint('Groupes : conversion impossible ($e)');
    _converting.remove(g.id);
  }
}

Future<T?> _run<T>(BuildContext context, Future<T> Function() action) async {
  try {
    return await action();
  } catch (e) {
    if (context.mounted) showGroupError(context, e);
    return null;
  }
}

Future<bool> _confirm(BuildContext context, String text, String action) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

Future<String?> _askName(
  BuildContext context,
  String title,
  String initial,
  int max,
) {
  final l10n = AppLocalizations.of(context);
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, maxLength: max, autofocus: true),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, cleanName(c.text, max: max)),
          child: Text(l10n.ok),
        ),
      ],
    ),
  ).whenComplete(c.dispose);
}

class _Menu extends StatelessWidget {
  const _Menu({required this.backend, required this.group});

  final GroupBackend backend;
  final Group group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final owner = group.isOwner(backend.uid);
    return PopupMenuButton<String>(
      onSelected: (v) async {
        switch (v) {
          case 'rename':
            final n = await _askName(
              context,
              l10n.groupsRename,
              group.name,
              maxGroupNameLength,
            );
            if (n != null && context.mounted) {
              await _run(context, () => backend.rename(group, n));
            }
          case 'me':
            final n = await _askName(
              context,
              l10n.groupsChangeMyName,
              groupsStore.myName ?? '',
              maxNameLength,
            );
            if (n != null && context.mounted) {
              await groupsStore.setMyName(n);
              if (context.mounted) {
                await _run(context, () => backend.setMyName(group, n));
              }
            }
          case 'quiz':
            await showQuizSettings(context, backend, group);
          case 'leave':
            if (await _confirm(
                  context,
                  l10n.groupsLeaveConfirm,
                  l10n.groupsLeave,
                ) &&
                context.mounted) {
              // En cas d'échec, on reste sur le cercle : on en est encore
              // membre.
              final left = await _run(context, () async {
                await backend.leave(group);
                return true;
              });
              if (left != true) return;
              await groupsStore.updatePending(group, const []);
              if (context.mounted) Navigator.pop(context);
            }
          case 'delete':
            if (await _confirm(
                  context,
                  l10n.groupsDeleteConfirm,
                  l10n.groupsDelete,
                ) &&
                context.mounted) {
              await _run(context, () => backend.delete(group));
              if (context.mounted) Navigator.pop(context);
            }
        }
      },
      itemBuilder: (_) => [
        if (owner)
          PopupMenuItem(value: 'rename', child: Text(l10n.groupsRename)),
        PopupMenuItem(value: 'me', child: Text(l10n.groupsChangeMyName)),
        if (owner) PopupMenuItem(value: 'quiz', child: Text(l10n.quizSettings)),
        PopupMenuItem(value: 'leave', child: Text(l10n.groupsLeave)),
        if (owner)
          PopupMenuItem(value: 'delete', child: Text(l10n.groupsDelete)),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.backend,
    required this.group,
    required this.members,
    required this.today,
  });

  final GroupBackend backend;
  final Group group;
  final List<Member> members;
  final DateTime today;

  Member get _me =>
      members.where((m) => m.uid == backend.uid).firstOrNull ??
      Member(uid: backend.uid, name: groupsStore.myName ?? '?');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = group;
    final bold = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.bold,
    );
    final current = members.where((m) => g.memberUids.contains(m.uid));
    final day = g.dayOn(today);
    final started = !g.legacy && day >= 1;
    final finished = !g.legacy && g.finishedOn(today);
    final streak = g.legacy ? 0 : circleStreak(g, current, today);
    final late = g.legacy ? const <int>[] : lateDays(g, _me, today);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // En-tête : khatma, rythme, avancement du cercle.
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(l10n.groupsKhatmaN(g.round), style: bold),
                    ),
                    Text(
                      riwayaLabel(g.riwaya),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                if (g.legacy) ...[
                  const SizedBox(height: 8),
                  Text(l10n.groupsConverting),
                ] else ...[
                  Text(
                    paceLabel(l10n, g.pace, g.total),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (g.lastDueDay(today) / g.totalDays).clamp(0.0, 1.0),
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                    color: SectionColors.wird,
                  ),
                  const SizedBox(height: 8),
                  if (!started)
                    Text(
                      l10n.groupsNotStarted(groupDayText(context, g.startDay!)),
                    )
                  else if (!finished)
                    Text(l10n.groupsDayOf(day, g.totalDays)),
                  Text(
                    [
                      if (streak > 0) l10n.groupsStreak(streak),
                      if (g.completedKhatmas > 0)
                        l10n.groupsCompletedKhatmas(g.completedKhatmas),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!g.legacy) WeekVerseCard(backend: backend, group: g, today: today),

        if (finished)
          _FinishedCard(backend: backend, group: g, members: current.toList())
        else if (started)
          _TodayCard(
            backend: backend,
            group: g,
            me: _me,
            members: current.toList(),
            day: day,
          ),

        if (!g.legacy) ...[
          const SizedBox(height: 16),
          QuizCard(backend: backend, group: g),
          if (g.hifzSura > 0 || g.isOwner(backend.uid)) ...[
            const SizedBox(height: 16),
            CircleHifzCard(
              backend: backend,
              group: g,
              members: current.toList(),
            ),
          ],
          const SizedBox(height: 16),
          RecapCard(
            backend: backend,
            group: g,
            members: current.toList(),
            today: today,
          ),
        ],

        if (late.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(l10n.groupsLateDays, style: bold),
          Text(l10n.groupsLateHelp, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          for (final d in late)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Checkbox(
                  value: false,
                  activeColor: SectionColors.wird,
                  onChanged: (_) => _markRead(context, backend, g, _me, d),
                ),
                title: Text(
                  l10n.groupsDayLabel(d, dayPortionLabel(l10n, g, d)),
                ),
                trailing: _ReadButton(group: g, day: d, compact: true),
              ),
            ),
        ],
        const SizedBox(height: 20),
        ..._membersSection(context, backend, g, members, day),
      ],
    );
  }
}

/// Coche la portion du jour [day] et la compte dans le wird d'aujourd'hui,
/// sans changer la position du wird personnel (choix de Sarah).
Future<void> _markRead(
  BuildContext context,
  GroupBackend backend,
  Group g,
  Member me,
  int day,
) async {
  await _run(context, () => backend.setRead(g, me, day, true));
  try {
    final r = await portionRange(g, day);
    if (r != null) {
      final (text, start, end) = r;
      await wirdStore.recordRead(groupRiwaya(g), text, [
        for (var i = start; i < end; i++) i,
      ], advance: false);
    }
  } catch (e) {
    debugPrint('Groupes : lecture non comptée dans le wird ($e)');
  }
}

/// Versets de la portion du jour [day] : texte, premier index et index de
/// fin (exclu). Null si les limites ne sont pas connues dans la riwaya.
Future<(QuranText, int, int)?> portionRange(Group g, int day) async {
  final text = await quranRepository.load(groupRiwaya(g));
  final (from, to) = g.portion(day);
  final n = text.allVerses.length;
  if (g.pace.unit == PaceUnit.page) {
    final end = to >= text.pageCount ? n : text.firstIndexOnPage(to + 1);
    return (text, text.firstIndexOnPage(from), end);
  }
  final d = await QuranDivisions.load(groupRiwaya(g), text);
  if (d == null) return null;
  final starts = g.pace.unit == PaceUnit.juz ? d.juzStarts : d.hizbStarts;
  return (text, starts[from - 1], to >= starts.length ? n : starts[to]);
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.backend,
    required this.group,
    required this.me,
    required this.members,
    required this.day,
  });

  final GroupBackend backend;
  final Group group;
  final Member me;
  final List<Member> members;
  final int day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = group;
    final read = me.hasRead(g.round, day);
    final count = members.where((m) => m.hasRead(g.round, day)).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.groupsTodayPortion, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              dayPortionLabel(l10n, g, day),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _ReadButton(group: g, day: day),
            const SizedBox(height: 8),
            if (read)
              Row(
                children: [
                  const Icon(Icons.check_circle, color: SectionColors.wird),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.groupsReadDone,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _run(context, () => backend.setRead(g, me, day, false)),
                    child: Text(l10n.groupsUndoRead),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _markRead(context, backend, g, me, day),
                  icon: const Icon(Icons.done),
                  label: Text(l10n.groupsIReadToday),
                ),
              ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: members.isEmpty ? 0 : count / members.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: SectionColors.groups,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.groupsReadCount(count, members.length),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _FinishedCard extends StatelessWidget {
  const _FinishedCard({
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
    final done = members.where((m) => m.finished(g)).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.groupsKhatmaDone,
              style: theme.textTheme.titleMedium?.copyWith(
                color: SectionColors.wird,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(l10n.groupsFinishedCount(done, members.length)),
            const SizedBox(height: 12),
            if (g.isOwner(backend.uid))
              FilledButton.icon(
                onPressed: () {
                  final now = DateTime.now();
                  _run(
                    context,
                    () => backend.nextKhatma(
                      g,
                      DateTime(now.year, now.month, now.day),
                    ),
                  );
                },
                icon: const Icon(Icons.replay),
                label: Text(l10n.groupsNextKhatma),
              )
            else
              Text(l10n.groupsNextKhatmaWait, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Membres : qui a lu aujourd'hui, signalement et retrait. Pas de
/// classement pour la lecture (choix de Sarah).
List<Widget> _membersSection(
  BuildContext context,
  GroupBackend backend,
  Group group,
  List<Member> members,
  int day,
) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final byUid = {for (final m in members) m.uid: m};
  final active = !group.legacy && day >= 1 && day <= group.totalDays;
  return [
    Text(
      l10n.groupsMembers(group.memberUids.length),
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 4),
    for (final uid in group.memberUids)
      if (byUid[uid] case final m?)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                backgroundColor: SectionColors.groups.withValues(alpha: 0.18),
                child: Text(m.name.characters.first.toUpperCase()),
              ),
              if (active && m.hasRead(group.round, day))
                const PositionedDirectional(
                  end: -4,
                  bottom: -4,
                  child: Icon(
                    Icons.check_circle,
                    size: 18,
                    color: SectionColors.wird,
                  ),
                ),
            ],
          ),
          title: Text(
            uid == backend.uid ? '${m.name} (${l10n.groupsYou})' : m.name,
          ),
          subtitle: Text(
            [
              if (group.isOwner(uid)) l10n.groupsOwner,
              if (active)
                m.hasRead(group.round, day)
                    ? l10n.groupsMemberReadToday
                    : l10n.groupsMemberNotYet,
            ].join(' · '),
          ),
          trailing: uid == backend.uid
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReportButton(
                      kind: ReportKind.member,
                      target: '${group.id}/$uid',
                      title: l10n.reportMemberTitle(m.name),
                      extra: {'name': m.name, 'group': group.name},
                    ),
                    if (group.isOwner(backend.uid))
                      IconButton(
                        tooltip: l10n.groupsRemoveMember,
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () async {
                          if (await _confirm(
                                context,
                                l10n.groupsRemoveConfirm(m.name),
                                l10n.groupsRemoveMember,
                              ) &&
                              context.mounted) {
                            await _run(
                              context,
                              () => backend.removeMember(group, uid),
                            );
                          }
                        },
                      ),
                  ],
                ),
        ),
  ];
}

/// « Lire » : ouvre le mushaf au début de la portion, en lecture libre (la
/// lecture compte dans le wird sans déplacer sa position).
class _ReadButton extends StatelessWidget {
  const _ReadButton({
    required this.group,
    required this.day,
    this.compact = false,
  });

  final Group group;
  final int day;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: portionRange(group, day),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return SizedBox(height: compact ? 24 : 40);
        }
        final r = snap.data;
        if (r == null) {
          return compact
              ? const SizedBox.shrink()
              : Text(
                  l10n.groupsReadInMushaf,
                  style: Theme.of(context).textTheme.bodySmall,
                );
        }
        void open() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MushafReaderScreen(
              riwaya: groupRiwaya(group),
              mode: ReaderMode.free,
              initialVerseIndex: r.$2,
            ),
          ),
        );
        if (compact) {
          return IconButton(
            tooltip: l10n.groupsRead,
            icon: const Icon(Icons.menu_book),
            onPressed: open,
          );
        }
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: open,
            icon: const Icon(Icons.menu_book),
            label: Text(l10n.groupsRead),
          ),
        );
      },
    );
  }
}

/// Reconstruit son contenu chaque minute (passage à minuit).
class _Tick extends StatefulWidget {
  const _Tick({required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<_Tick> createState() => _TickState();
}

class _TickState extends State<_Tick> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}
