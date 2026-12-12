import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../reports/reports.dart';
import '../quran/divisions.dart';
import '../quran/quran_repository.dart';
import '../reader/mushaf_reader_screen.dart';

import 'package:intl/intl.dart' show DateFormat;

import '../app/hijri_date.dart' show latinDigits;
import 'group_backend.dart';
import 'group_rounds.dart';
import 'group_models.dart';
import 'groups_screen.dart';
import 'groups_store.dart';

/// Un cercle : khatma en cours, mes parts, membres, réglages.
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
            stream: backend.parts(g.id, g.round),
            builder: (context, partsSnap) => StreamBuilder(
              stream: backend.members(g.id),
              builder: (context, membersSnap) {
                final parts = partsSnap.data;
                if (parts == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final members = membersSnap.data ?? const <Member>[];
                if (!g.kind.assigned) {
                  final progress = KhatmaProgress(g.split, parts);
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => groupsStore.updatePending(
                      g,
                      pendingFor(g, parts, backend.uid, DateTime.now()),
                    ),
                  );
                  return _Body(
                    backend: backend,
                    group: g,
                    progress: progress,
                    members: members,
                  );
                }
                // Réparti : l'état dépend de l'heure (échéance), on
                // rafraîchit chaque minute.
                return _Tick(
                  builder: (context, now) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      groupsStore.updatePending(
                        g,
                        pendingFor(g, parts, backend.uid, now),
                      );
                      maybeStartRound(backend, g, parts, now);
                    });
                    return _AssignedBody(
                      backend: backend,
                      group: g,
                      parts: parts,
                      members: members,
                      now: now,
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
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
          case 'leaderboard':
            await _run(
              context,
              () => backend.setLeaderboard(group, !group.leaderboard),
            );
          case 'leave':
            if (await _confirm(
                  context,
                  l10n.groupsLeaveConfirm,
                  l10n.groupsLeave,
                ) &&
                context.mounted) {
              await _run(context, () => backend.leave(group));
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
        if (owner)
          CheckedPopupMenuItem(
            value: 'leaderboard',
            checked: group.leaderboard,
            child: Text(l10n.groupsLeaderboardOn),
          ),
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
    required this.progress,
    required this.members,
  });

  final GroupBackend backend;
  final Group group;
  final KhatmaProgress progress;
  final List<Member> members;

  String _label(AppLocalizations l10n, int n) =>
      partLabel(l10n, group.split, n);

  String get _myName =>
      members.where((m) => m.uid == backend.uid).firstOrNull?.name ??
      groupsStore.myName ??
      '?';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mine = progress.partsOf(backend.uid);
    final free = progress.firstFree;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Progression de la khatma.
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
                      child: Text(
                        l10n.groupsKhatmaN(group.round),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      riwayaLabel(group.riwaya),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress.ratio,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                  color: SectionColors.wird,
                ),
                const SizedBox(height: 8),
                Text(l10n.groupsDoneOf(progress.done, progress.total)),
                Text(
                  [
                    l10n.groupsFreeParts(progress.free),
                    if (group.completedKhatmas > 0)
                      l10n.groupsCompletedKhatmas(group.completedKhatmas),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                if (progress.complete) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.groupsKhatmaDone,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: SectionColors.wird,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () =>
                        _run(context, () => backend.nextRound(group)),
                    icon: const Icon(Icons.replay),
                    label: Text(l10n.groupsNextKhatma),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Mes parts.
        Text(
          l10n.groupsMyParts,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (mine.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l10n.groupsNoPart),
          ),
        for (final p in mine)
          _MyPartTile(backend: backend, group: group, part: p),
        if (free != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () =>
                  _run(context, () => backend.claim(group, free, _myName)),
              icon: const Icon(Icons.add_task),
              label: Text('${l10n.groupsTakeNext} (${_label(l10n, free)})'),
            ),
          ),
        const SizedBox(height: 20),

        // Toutes les parts.
        Text(
          l10n.groupsAllParts,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: group.split == KhatmaSplit.juz ? 6 : 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var n = 1; n <= progress.total; n++)
              _PartCell(
                number: n,
                part: progress.byNumber[n],
                mine: progress.byNumber[n]?.uid == backend.uid,
                onTap: () => _tapPart(context, n),
              ),
          ],
        ),
        const SizedBox(height: 20),

        ..._membersSection(
          context,
          backend,
          group,
          members,
          (uid) => progress.partsOf(uid).length,
        ),
      ],
    );
  }

  Future<void> _tapPart(BuildContext context, int n) async {
    final l10n = AppLocalizations.of(context);
    final p = progress.byNumber[n];
    if (p == null) {
      if (await _confirm(
            context,
            l10n.groupsTakePart(_label(l10n, n)),
            l10n.groupsTake,
          ) &&
          context.mounted) {
        await _run(context, () => backend.claim(group, n, _myName));
      }
      return;
    }
    if (p.uid == backend.uid) {
      return _partActions(context, backend, group, p);
    }
    final owner = group.isOwner(backend.uid);
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(_label(l10n, n)),
              subtitle: Text(
                p.done ? l10n.groupsDoneBy(p.name) : l10n.groupsTakenBy(p.name),
              ),
            ),
            _ReadTile.part(group: group, number: n),
            if (owner && !p.done)
              ListTile(
                leading: const Icon(Icons.undo),
                title: Text(l10n.groupsRelease),
                onTap: () {
                  Navigator.pop(context);
                  _run(context, () => backend.release(group, p));
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Membres (avec signalement et retrait) puis classement facultatif.
List<Widget> _membersSection(
  BuildContext context,
  GroupBackend backend,
  Group group,
  List<Member> members,
  int Function(String uid) partsCount,
) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final byUid = {for (final m in members) m.uid: m};
  return [
    // Membres.
    Text(
      l10n.groupsMembers(group.memberUids.length),
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 4),
    for (final uid in group.memberUids)
      if (byUid[uid] case final m?)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: SectionColors.groups.withValues(alpha: 0.18),
            child: Text(m.name.characters.first.toUpperCase()),
          ),
          title: Text(
            uid == backend.uid ? '${m.name} (${l10n.groupsYou})' : m.name,
          ),
          subtitle: Text(
            [
              if (group.isOwner(uid)) l10n.groupsOwner,
              l10n.groupsMemberParts(partsCount(uid)),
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

    // Classement facultatif.
    if (group.leaderboard) ...[
      const SizedBox(height: 20),
      Text(
        l10n.groupsLeaderboard,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(l10n.groupsLeaderboardHelp, style: theme.textTheme.bodySmall),
      const SizedBox(height: 4),
      for (final (i, m) in ranking(members).indexed)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Text(
            '${i + 1}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: i == 0 ? ImtidadColors.deepGold : null,
            ),
          ),
          title: Text(m.name),
          trailing: Text(l10n.groupsPartsRead(m.doneCount)),
        ),
    ],
  ];
}

Future<void> _partActions(
  BuildContext context,
  GroupBackend backend,
  Group group,
  Part p,
) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(partLabel(l10n, group.split, p.number))),
          _ReadTile.part(group: group, number: p.number),
          ListTile(
            leading: Icon(p.done ? Icons.remove_done : Icons.done),
            title: Text(p.done ? l10n.groupsMarkUndone : l10n.groupsMarkDone),
            onTap: () {
              Navigator.pop(sheet);
              _run(context, () => backend.setDone(group, p, !p.done));
            },
          ),
          if (!p.done)
            ListTile(
              leading: const Icon(Icons.undo),
              title: Text(l10n.groupsRelease),
              onTap: () {
                Navigator.pop(sheet);
                _run(context, () => backend.release(group, p));
              },
            ),
        ],
      ),
    ),
  );
}

class _MyPartTile extends StatelessWidget {
  const _MyPartTile({
    required this.backend,
    required this.group,
    required this.part,
  });

  final GroupBackend backend;
  final Group group;
  final Part part;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Checkbox(
          value: part.done,
          activeColor: SectionColors.wird,
          onChanged: (v) =>
              _run(context, () => backend.setDone(group, part, v ?? false)),
        ),
        title: Text(
          partLabel(l10n, group.split, part.number),
          style: TextStyle(
            decoration: part.done ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(part.done ? l10n.groupsMarkDone : l10n.groupsMarkUndone),
        trailing: const Icon(Icons.more_vert),
        onTap: () => _partActions(context, backend, group, part),
      ),
    );
  }
}

/// « Lire » : ouvre le mushaf au début de la part, quand les limites sont
/// connues pour la riwaya du cercle (juz'/hizb : Hafs pour l'instant ;
/// pages : les deux riwayas).
class _ReadTile extends StatelessWidget {
  const _ReadTile({
    required this.group,
    required this.unit,
    required this.from,
    this.inSheet = true,
  });

  _ReadTile.part({required this.group, required int number})
    : unit = slotUnit(group),
      from = number,
      inSheet = true;

  final Group group;
  final PartUnit unit;
  final int from;

  /// Dans une feuille du bas : la fermer avant d'ouvrir le mushaf.
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final riwaya = groupRiwaya(group);
    return FutureBuilder(
      future: () async {
        final text = await quranRepository.load(riwaya);
        if (unit == PartUnit.page) return text.firstIndexOnPage(from);
        final d = await QuranDivisions.load(riwaya, text);
        if (d == null) return null;
        return (unit == PartUnit.juz ? d.juzStarts : d.hizbStarts)[from - 1];
      }(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(height: 56);
        }
        final start = snap.data;
        if (start == null) {
          return ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            subtitle: Text(l10n.groupsReadInMushaf),
          );
        }
        return ListTile(
          leading: const Icon(Icons.menu_book),
          title: Text(l10n.groupsRead),
          onTap: () {
            if (inSheet) Navigator.pop(context);
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MushafReaderScreen(
                  riwaya: riwaya,
                  mode: ReaderMode.free,
                  initialVerseIndex: start,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _PartCell extends StatelessWidget {
  const _PartCell({
    required this.number,
    required this.part,
    required this.mine,
    required this.onTap,
  });

  final int number;
  final Part? part;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = part;
    final Color bg;
    final Color fg;
    if (p == null) {
      bg = Colors.transparent;
      fg = theme.colorScheme.onSurface;
    } else if (p.done) {
      bg = SectionColors.wird;
      fg = Colors.white;
    } else {
      bg = (mine ? SectionColors.groups : theme.colorScheme.outline).withValues(
        alpha: 0.25,
      );
      fg = theme.colorScheme.onSurface;
    }
    return Tooltip(
      message: p?.name ?? '',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: mine ? SectionColors.groups : theme.colorScheme.outline,
              width: mine ? 2 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$number',
                style: TextStyle(fontWeight: FontWeight.bold, color: fg),
              ),
              if (p != null)
                Text(
                  p.done ? '✓' : p.name.characters.first.toUpperCase(),
                  style: TextStyle(fontSize: 10, color: fg),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reconstruit son contenu chaque minute (échéances, parts en retard).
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

String _dateTime(BuildContext context, int ms) {
  final lang = Localizations.localeOf(context).languageCode;
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return latinDigits(DateFormat.MMMEd(lang).add_Hm().format(d));
}

/// Cercle à répartition automatique : khatma du jour, de la semaine ou
/// entrée libre.
class _AssignedBody extends StatelessWidget {
  const _AssignedBody({
    required this.backend,
    required this.group,
    required this.parts,
    required this.members,
    required this.now,
  });

  final GroupBackend backend;
  final Group group;
  final List<Part> parts;
  final List<Member> members;
  final DateTime now;

  String get _myName =>
      members.where((m) => m.uid == backend.uid).firstOrNull?.name ??
      groupsStore.myName ??
      '?';

  String _nameOf(String uid) =>
      members.where((m) => m.uid == uid).firstOrNull?.name ?? '?';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final g = group;
    final me = backend.uid;
    final states = slotStates(g, parts, now);
    final done = states.where((s) => s.done).length;
    final mine = states.where((s) => s.reader == me).toList();
    final takenFromMe = states
        .where((s) => s.slot.assignee == me && s.part != null && s.reader != me)
        .toList();
    final toTake = states
        .where((s) => s.available && s.slot.assignee != me)
        .toList();
    final allDone = states.isNotEmpty && done == states.length;
    final bold = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.bold,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // En-tête : type, progression, échéance.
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
                      child: Text(
                        g.waiting
                            ? kindLabel(l10n, g.kind)
                            : l10n.groupsKhatmaN(g.round),
                        style: bold,
                      ),
                    ),
                    Text(
                      riwayaLabel(g.riwaya),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                if (!g.waiting)
                  Text(
                    kindLabel(l10n, g.kind),
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 12),
                if (g.waiting) ...[
                  Text(
                    g.kind != GroupKind.open
                        ? l10n.groupsWaiting(g.memberUids.length, g.target)
                        : g.isOwner(me)
                        ? l10n.groupsWaitingOpen(g.memberUids.length)
                        : l10n.groupsWaitingStart,
                  ),
                  if (g.kind != GroupKind.open) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (g.memberUids.length / g.target).clamp(0.0, 1.0),
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                      color: SectionColors.groups,
                    ),
                  ],
                  if (g.isOwner(me)) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        if (await _confirm(
                              context,
                              l10n.groupsStartConfirm(g.memberUids.length),
                              l10n.groupsStartNow,
                            ) &&
                            context.mounted) {
                          await _run(
                            context,
                            () => startRoundNow(backend, g, DateTime.now()),
                          );
                        }
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.groupsStartNow),
                    ),
                  ],
                ] else ...[
                  LinearProgressIndicator(
                    value: states.isEmpty ? 0 : done / states.length,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                    color: SectionColors.wird,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.groupsProgressSlots(done, states.length)),
                  Text(
                    [
                      if (g.deadline case final d?)
                        l10n.groupsDeadline(_dateTime(context, d))
                      else
                        l10n.groupsNoDeadline,
                      if (g.completedKhatmas > 0)
                        l10n.groupsCompletedKhatmas(g.completedKhatmas),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (allDone) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.groupsKhatmaDone,
                      style: bold?.copyWith(color: SectionColors.wird),
                    ),
                    if (g.deadline case final d?
                        when d > now.millisecondsSinceEpoch)
                      Text(l10n.groupsNextKhatmaAt(_dateTime(context, d))),
                  ],
                ],
              ],
            ),
          ),
        ),

        if (!g.waiting) ...[
          const SizedBox(height: 20),
          Text(l10n.groupsMyParts, style: bold),
          const SizedBox(height: 8),
          if (mine.isEmpty && takenFromMe.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l10n.groupsNoSlot),
            ),
          for (final s in takenFromMe)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: theme.colorScheme.surfaceContainerHighest,
              child: ListTile(
                leading: const Icon(Icons.handshake_outlined),
                title: Text(
                  l10n.groupsYourPartTaken(
                    slotLabel(l10n, g, s.slot),
                    s.part!.name,
                  ),
                ),
              ),
            ),
          for (final s in mine) _mySlot(context, s),

          if (toTake.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(l10n.groupsLateParts, style: bold),
            Text(l10n.groupsLateHelp, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            for (final s in toTake)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(slotLabel(l10n, g, s.slot)),
                  subtitle: Text(_nameOf(s.slot.assignee)),
                  trailing: FilledButton.tonal(
                    onPressed: () => _takeOver(context, s),
                    child: Text(l10n.groupsReadInstead),
                  ),
                ),
              ),
          ],

          const SizedBox(height: 20),
          Text(l10n.groupsAllParts, style: bold),
          const SizedBox(height: 4),
          for (final s in states) _slotTile(context, s),
        ],
        const SizedBox(height: 20),
        ..._membersSection(
          context,
          backend,
          g,
          members,
          (uid) => states.where((s) => s.reader == uid).length,
        ),
      ],
    );
  }

  Widget _mySlot(BuildContext context, SlotState s) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = s.part;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: Icon(
                s.done ? Icons.check_circle : Icons.radio_button_unchecked,
                color: s.done ? SectionColors.wird : null,
              ),
              title: Text(
                slotLabel(l10n, group, s.slot),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  decoration: s.done ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                [
                  if (s.takenOver)
                    l10n.groupsInsteadOf(_nameOf(s.slot.assignee)),
                  if (s.late) l10n.groupsLate,
                ].join(' · '),
                style: s.late
                    ? TextStyle(color: theme.colorScheme.error)
                    : null,
              ),
            ),
            if (!s.done)
              _ReadTile(
                group: group,
                unit: slotUnit(group),
                from: s.slot.from,
                inSheet: false,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: s.done
                  ? TextButton.icon(
                      onPressed: () => _run(context, () async {
                        await backend.setDone(group, p!, false);
                        if (p.takenFrom == null) {
                          await backend.release(group, p);
                        }
                      }),
                      icon: const Icon(Icons.undo),
                      label: Text(l10n.groupsMarkUndone),
                    )
                  : FilledButton.icon(
                      onPressed: () => _run(
                        context,
                        () => p == null
                            ? backend.completeSlot(group, s.slot, _myName)
                            : backend.setDone(group, p, true),
                      ),
                      icon: const Icon(Icons.done),
                      label: Text(l10n.groupsMarkRead),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotTile(BuildContext context, SlotState s) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = s.part?.name ?? _nameOf(s.slot.assignee);
    final mine = s.reader == backend.uid;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        s.done
            ? Icons.check_circle
            : s.late
            ? Icons.schedule
            : Icons.radio_button_unchecked,
        color: s.done
            ? SectionColors.wird
            : s.late
            ? theme.colorScheme.error
            : null,
      ),
      title: Text(
        slotLabel(l10n, group, s.slot),
        style: mine ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
      subtitle: Text(
        [
          mine ? '$name (${l10n.groupsYou})' : name,
          if (s.takenOver) l10n.groupsInsteadOf(_nameOf(s.slot.assignee)),
        ].join(' · '),
      ),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(slotLabel(l10n, group, s.slot)),
                subtitle: Text(
                  s.done
                      ? l10n.groupsDoneBy(name)
                      : s.takenOver
                      ? l10n.groupsTakenOverBy(name)
                      : l10n.groupsTakenBy(name),
                ),
              ),
              _ReadTile(group: group, unit: slotUnit(group), from: s.slot.from),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _takeOver(BuildContext context, SlotState s) async {
    final l10n = AppLocalizations.of(context);
    if (await _confirm(
          context,
          l10n.groupsReadInsteadConfirm(
            slotLabel(l10n, group, s.slot),
            _nameOf(s.slot.assignee),
          ),
          l10n.groupsReadInstead,
        ) &&
        context.mounted) {
      await _run(context, () => backend.takeOver(group, s.slot, _myName));
    }
  }
}
