import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/share.dart';
import '../app/theme.dart';
import '../quran/quran_repository.dart';
import '../tabs/home_tab.dart' show TintedIcon;
import 'group_backend.dart';
import 'group_models.dart';
import 'group_screen.dart';
import 'groups_store.dart';

const groupsColor = SectionColors.groups;

String partLabel(AppLocalizations l10n, KhatmaSplit split, int n) =>
    split == KhatmaSplit.juz ? l10n.juzLabel(n) : l10n.hizbLabel(n);

String itemLabel(AppLocalizations l10n, PendingItem p) => switch (p.unit) {
  PartUnit.juz => l10n.juzLabel(p.from),
  PartUnit.hizb =>
    p.from == p.to
        ? l10n.hizbLabel(p.from)
        : l10n.groupsHizbRange(p.from, p.to),
  PartUnit.page =>
    p.from == p.to ? l10n.groupsPage(p.from) : l10n.groupsPages(p.from, p.to),
};

String slotLabel(AppLocalizations l10n, Group g, Slot s) =>
    itemLabel(l10n, PendingItem(slotUnit(g), s.from, s.to));

String kindLabel(AppLocalizations l10n, GroupKind k) => switch (k) {
  GroupKind.daily => l10n.groupsKindDaily,
  GroupKind.weekly => l10n.groupsKindWeekly,
  GroupKind.open => l10n.groupsKindOpen,
  GroupKind.free => l10n.groupsKindFree,
};

String riwayaLabel(String riwaya) => riwaya == 'warsh' ? 'ورش' : 'حفص';

String groupErrorText(AppLocalizations l10n, Object e) => switch (e) {
  GroupException(error: GroupError.unknownCode) => l10n.groupsErrUnknownCode,
  GroupException(error: GroupError.full) => l10n.groupsErrFull,
  GroupException(error: GroupError.partTaken) => l10n.groupsErrPartTaken,
  GroupException(error: GroupError.offline) => l10n.groupsOffline,
  _ => l10n.groupsErrGeneric,
};

void showGroupError(BuildContext context, Object e) {
  debugPrint('Groupes : $e');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(groupErrorText(AppLocalizations.of(context), e))),
  );
}

Future<void> openGroups(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const GroupsScreen()));

/// Liste des cercles, création et invitation par code.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late Future<GroupBackend?> _backend = groupsStore.connect();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.groupsTitle)),
      body: FutureBuilder(
        future: _backend,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final backend = snap.data;
          if (backend == null) {
            return _Unavailable(
              text: l10n.groupsOffline,
              onRetry: () => setState(() => _backend = groupsStore.connect()),
            );
          }
          return StreamBuilder(
            stream: backend.myGroups(),
            builder: (context, snap) {
              if (snap.hasError) {
                return _Unavailable(
                  text: l10n.groupsOffline,
                  onRetry: () => setState(() {}),
                );
              }
              final groups = snap.data;
              if (groups == null) {
                return const Center(child: CircularProgressIndicator());
              }
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => groupsStore.keepPendingFor(groups.map((g) => g.id)),
              );
              return _List(backend: backend, groups: groups);
            },
          );
        },
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TintedIcon(Icons.groups, groupsColor),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).groupsRetry),
            ),
          ],
        ],
      ),
    ),
  );
}

class _List extends StatelessWidget {
  const _List({required this.backend, required this.groups});

  final GroupBackend backend;
  final List<Group> groups;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const TintedIcon(Icons.groups, groupsColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.groupsHomeTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(l10n.groupsIntro),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.groupsPrivacy,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => _create(context),
          icon: const Icon(Icons.add),
          label: Text(l10n.groupsCreate),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _join(context),
          icon: const Icon(Icons.vpn_key_outlined),
          label: Text(l10n.groupsJoin),
        ),
        const SizedBox(height: 16),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.groupsEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        for (final g in groups) _GroupTile(backend: backend, group: g),
      ],
    );
  }

  Future<void> _create(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<_CreateResult>(
      context: context,
      builder: (_) => const _CreateDialog(),
    );
    if (result == null || !context.mounted) return;
    final me = result.me;
    try {
      await groupsStore.setMyName(me);
      // Entrée libre : les pages du mushaf de la riwaya.
      final total = result.kind == GroupKind.open
          ? (await quranRepository.load(appSettings.riwaya)).pageCount
          : 60;
      final g = await backend.create(
        name: result.name,
        split: result.split,
        riwaya: appSettings.riwaya.name,
        memberName: me,
        kind: result.kind,
        target:
            result.kind == GroupKind.daily || result.kind == GroupKind.weekly
            ? result.target
            : 0,
        delayDays: result.delay,
        total: total,
      );
      await groupsStore.markJoined();
      if (!context.mounted) return;
      await showInvite(context, g, intro: l10n.groupsCreated);
      if (!context.mounted) return;
      await openGroup(context, backend, g.id);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
    }
  }

  Future<void> _join(BuildContext context) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _JoinDialog(),
    );
    if (result == null || !context.mounted) return;
    final (code, me) = result;
    try {
      await groupsStore.setMyName(me);
      final g = await backend.join(code, me);
      await groupsStore.markJoined();
      if (context.mounted) await openGroup(context, backend, g.id);
    } catch (e) {
      if (context.mounted) showGroupError(context, e);
    }
  }
}

Future<void> openGroup(BuildContext context, GroupBackend backend, String id) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(backend: backend, groupId: id),
      ),
    );

/// Code et texte d'invitation, à envoyer par WhatsApp ou à copier.
Future<void> showInvite(BuildContext context, Group g, {String? intro}) {
  final l10n = AppLocalizations.of(context);
  final text = l10n.groupsShareText(g.name, g.code);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.groupsCode),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (intro != null) ...[Text(intro), const SizedBox(height: 16)],
          SelectableText(
            g.code,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 6),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => sendShare(context, text),
              icon: const Icon(Icons.send_outlined),
              label: Text(l10n.shareWhatsApp),
            ),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.groupsCodeCopied)));
            Navigator.pop(context);
          },
          icon: const Icon(Icons.copy),
          label: Text(l10n.groupsCopyInvite),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.backend, required this.group});

  final GroupBackend backend;
  final Group group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return StreamBuilder(
      stream: backend.parts(group.id, group.round),
      builder: (context, snap) {
        final parts = snap.data ?? const <Part>[];
        final now = DateTime.now();
        final mine = pendingFor(group, parts, backend.uid, now);
        final (done, total) = groupProgress(group, parts, now);
        if (snap.hasData) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => groupsStore.updatePending(group, mine),
          );
        }
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openGroup(context, backend, group.id),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          group.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!group.waiting)
                        Text(
                          l10n.groupsKhatmaN(group.round),
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: group.waiting
                        ? (group.target == 0
                              ? 0
                              : (group.memberUids.length / group.target).clamp(
                                  0.0,
                                  1.0,
                                ))
                        : total == 0
                        ? 0
                        : done / total,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: group.waiting
                        ? SectionColors.groups
                        : SectionColors.wird,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      kindLabel(l10n, group.kind),
                      if (group.waiting && group.kind == GroupKind.open)
                        l10n.groupsWaitingStart
                      else if (group.waiting)
                        l10n.groupsWaitingShort(
                          group.memberUids.length,
                          group.target,
                        )
                      else
                        l10n.groupsDoneOf(done, total),
                      l10n.groupsMembers(group.memberUids.length),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (mine.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.groupsHomePending(
                        mine.map((p) => itemLabel(l10n, p)).join(', '),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

typedef _CreateResult = ({
  String name,
  String me,
  GroupKind kind,
  KhatmaSplit split,
  int target,
  int delay,
});

class _CreateDialog extends StatefulWidget {
  const _CreateDialog();

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  final _name = TextEditingController();
  final _me = TextEditingController(text: groupsStore.myName);
  var _kind = GroupKind.daily;
  var _split = KhatmaSplit.juz;
  var _target = 30;
  var _delay = 7;

  @override
  void dispose() {
    _name.dispose();
    _me.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = cleanName(_name.text, max: maxGroupNameLength);
    final me = cleanName(_me.text);
    String sub(GroupKind k) => switch (k) {
      GroupKind.daily => l10n.groupsKindDailySub,
      GroupKind.weekly => l10n.groupsKindWeeklySub,
      GroupKind.open => l10n.groupsKindOpenSub,
      GroupKind.free => l10n.groupsKindFreeSub,
    };
    return AlertDialog(
      title: Text(l10n.groupsCreate),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              maxLength: maxGroupNameLength,
              decoration: InputDecoration(
                labelText: l10n.groupsName,
                hintText: l10n.groupsNameHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _me,
              maxLength: maxNameLength,
              decoration: InputDecoration(
                labelText: l10n.groupsMyName,
                hintText: l10n.groupsMyNameHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Text(l10n.groupsKind, style: theme.textTheme.titleSmall),
            RadioGroup<GroupKind>(
              groupValue: _kind,
              onChanged: (v) => setState(() => _kind = v ?? _kind),
              child: Column(
                children: [
                  for (final k in [
                    GroupKind.daily,
                    GroupKind.weekly,
                    GroupKind.open,
                    GroupKind.free,
                  ])
                    RadioListTile(
                      value: k,
                      contentPadding: EdgeInsets.zero,
                      title: Text(kindLabel(l10n, k)),
                      subtitle: Text(sub(k)),
                    ),
                ],
              ),
            ),
            if (_kind == GroupKind.daily || _kind == GroupKind.weekly) ...[
              DropdownButtonFormField<int>(
                initialValue: _target,
                decoration: InputDecoration(labelText: l10n.groupsTarget),
                items: [
                  for (final n in targetChoices)
                    DropdownMenuItem(
                      value: n,
                      child: Text('$n · ${l10n.groupsTargetEach(60 ~/ n)}'),
                    ),
                ],
                onChanged: (v) => setState(() => _target = v ?? _target),
              ),
            ],
            if (_kind == GroupKind.open)
              DropdownButtonFormField<int>(
                initialValue: _delay,
                decoration: InputDecoration(labelText: l10n.groupsDelay),
                items: [
                  for (final d in delayChoices)
                    DropdownMenuItem(
                      value: d,
                      child: Text(
                        d == 0 ? l10n.groupsDelayNone : l10n.groupsDelayDays(d),
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _delay = v ?? _delay),
              ),
            if (_kind == GroupKind.free) ...[
              Text(l10n.groupsSplit),
              RadioGroup<KhatmaSplit>(
                groupValue: _split,
                onChanged: (v) => setState(() => _split = v ?? _split),
                child: Column(
                  children: [
                    RadioListTile(
                      value: KhatmaSplit.juz,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.groupsSplitJuz),
                    ),
                    RadioListTile(
                      value: KhatmaSplit.hizb,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.groupsSplitHizb),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              l10n.groupsRiwaya(riwayaLabel(appSettings.riwaya.name)),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: name == null || me == null
              ? null
              : () => Navigator.pop<_CreateResult>(context, (
                  name: name,
                  me: me,
                  kind: _kind,
                  split: _kind == GroupKind.free ? _split : KhatmaSplit.hizb,
                  target: _target,
                  delay: _kind == GroupKind.open ? _delay : 0,
                )),
          child: Text(l10n.groupsCreate),
        ),
      ],
    );
  }
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();

  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  final _code = TextEditingController();
  final _me = TextEditingController(text: groupsStore.myName);

  @override
  void dispose() {
    _code.dispose();
    _me.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final code = normalizeCode(_code.text);
    final me = cleanName(_me.text);
    return AlertDialog(
      title: Text(l10n.groupsJoin),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l10n.groupsCode,
              hintText: l10n.groupsCodeHint,
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _me,
            maxLength: maxNameLength,
            decoration: InputDecoration(
              labelText: l10n.groupsMyName,
              hintText: l10n.groupsMyNameHint,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: code == null || me == null
              ? null
              : () => Navigator.pop(context, (code, me)),
          child: Text(l10n.groupsJoin),
        ),
      ],
    );
  }
}

/// Riwaya enregistrée dans le cercle.
Riwaya groupRiwaya(Group g) => g.riwaya == 'warsh' ? Riwaya.warsh : Riwaya.hafs;
