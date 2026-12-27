import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/settings.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../app/share.dart';
import '../app/theme.dart';
import '../quran/quran_repository.dart';
import '../tabs/home_tab.dart' show TintedIcon;
import 'group_backend.dart';
import 'group_models.dart';
import 'group_screen.dart';
import 'groups_store.dart';

const groupsColor = SectionColors.groups;

String itemLabel(AppLocalizations l10n, PendingItem p) =>
    portionLabel(l10n, p.unit, p.from, p.to);

String portionLabel(AppLocalizations l10n, PaceUnit unit, int from, int to) =>
    switch (unit) {
      PaceUnit.juz =>
        from == to ? l10n.juzLabel(from) : l10n.groupsJuzRange(from, to),
      PaceUnit.hizb =>
        from == to ? l10n.hizbLabel(from) : l10n.groupsHizbRange(from, to),
      PaceUnit.page =>
        from == to ? l10n.groupsPage(from) : l10n.groupsPages(from, to),
    };

/// Portion du jour [day] du cercle [g].
String dayPortionLabel(AppLocalizations l10n, Group g, int day) {
  final (from, to) = g.portion(day);
  return portionLabel(l10n, g.pace.unit, from, to);
}

String paceLabel(AppLocalizations l10n, Pace p, int total) {
  final days = (total / p.perDay).ceil();
  return switch (p.unit) {
    PaceUnit.juz => l10n.groupsPaceJuz(p.perDay, days),
    PaceUnit.hizb => l10n.groupsPaceHizb(p.perDay, days),
    PaceUnit.page => l10n.groupsPacePages(p.perDay, days),
  };
}

String riwayaLabel(String riwaya) => riwaya == 'warsh' ? 'ورش' : 'حفص';

String groupErrorText(AppLocalizations l10n, Object e) => switch (e) {
  GroupException(error: GroupError.unknownCode) => l10n.groupsErrUnknownCode,
  GroupException(error: GroupError.full) => l10n.groupsErrFull(maxMembers),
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
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.groups, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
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
                Text(l10n.groupsLimit(maxMembers)),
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
    final riwaya = appSettings.riwaya;
    final pageCount = (await quranRepository.load(riwaya)).pageCount;
    if (!context.mounted) return;
    final result = await showDialog<_CreateResult>(
      context: context,
      builder: (_) => _CreateDialog(pageCount: pageCount),
    );
    if (result == null || !context.mounted) return;
    final me = result.me;
    try {
      await groupsStore.setMyName(me);
      final g = await backend.create(
        name: result.name,
        riwaya: riwaya.name,
        memberName: me,
        pace: result.pace,
        total: unitsIn(result.pace.unit, pageCount),
        startDay: result.start,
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
    builder: (context) => PopupDialog(
      icon: Icons.group_add_outlined,
      color: SectionColors.groups,
      title: Text(l10n.groupsCode),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (intro != null) ...[
            Text(intro, textAlign: TextAlign.center),
            const SizedBox(height: 16),
          ],
          SelectableText(
            g.code,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 6),
          ),
        ],
      ),
      actions: [
        FilledButton.icon(
          onPressed: () => sendShare(context, text),
          icon: const Icon(Icons.send_outlined),
          label: Text(l10n.shareWhatsApp),
        ),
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
    final g = group;
    return StreamBuilder(
      stream: backend.members(g.id),
      builder: (context, snap) {
        final members = snap.data ?? const <Member>[];
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final mine = pendingFor(g, members, backend.uid, today);
        if (snap.hasData) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => groupsStore.updatePending(g, mine),
          );
        }
        final day = g.dayOn(today);
        final readToday = members
            .where((m) => g.memberUids.contains(m.uid))
            .where((m) => m.hasRead(g.round, day))
            .length;
        final String status;
        if (g.legacy) {
          status = l10n.groupsConverting;
        } else if (day < 1) {
          status = l10n.groupsNotStarted(_day(context, g.startDay!));
        } else if (g.finishedOn(today)) {
          status = l10n.groupsKhatmaDone;
        } else {
          status = [
            l10n.groupsDayOf(day, g.totalDays),
            l10n.groupsReadCount(readToday, g.memberUids.length),
          ].join(' · ');
        }
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openGroup(context, backend, g.id),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        l10n.groupsKhatmaN(g.round),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: g.legacy
                        ? 0
                        : (g.lastDueDay(today) / g.totalDays).clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: SectionColors.wird,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      status,
                      l10n.groupsMembers(g.memberUids.length),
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

/// Date courte (« mar. 16 déc. »), en chiffres latins.
String _day(BuildContext context, DateTime d) {
  final lang = Localizations.localeOf(context).languageCode;
  return latinDigits(DateFormat.MMMEd(lang).format(d));
}

String groupDayText(BuildContext context, DateTime d) => _day(context, d);

typedef _CreateResult = ({String name, String me, Pace pace, DateTime start});

class _CreateDialog extends StatefulWidget {
  const _CreateDialog({required this.pageCount});

  /// Pages du mushaf de la riwaya, pour le rythme en pages.
  final int pageCount;

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  final _name = TextEditingController();
  final _me = TextEditingController(text: groupsStore.myName);

  /// Un des [paceChoices], ou null pour des pages par jour.
  Pace? _pace = Pace.juz;
  var _pages = 10;
  var _tomorrow = false;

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
    final pages = widget.pageCount;
    return PopupDialog(
      icon: Icons.groups_outlined,
      color: SectionColors.groups,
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
            Text(l10n.groupsPace, style: theme.textTheme.titleSmall),
            Text(l10n.groupsPaceHelp, style: theme.textTheme.bodySmall),
            RadioGroup<Pace?>(
              groupValue: _pace,
              onChanged: (v) => setState(() => _pace = v),
              child: Column(
                children: [
                  for (final p in paceChoices)
                    RadioListTile<Pace?>(
                      value: p,
                      contentPadding: EdgeInsets.zero,
                      title: Text(paceLabel(l10n, p, unitsIn(p.unit, pages))),
                    ),
                  RadioListTile<Pace?>(
                    value: null,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.groupsPaceByPages),
                  ),
                ],
              ),
            ),
            if (_pace == null)
              DropdownButtonFormField<int>(
                initialValue: _pages,
                items: [
                  for (final n in pagesPerDayChoices)
                    DropdownMenuItem(
                      value: n,
                      child: Text(
                        paceLabel(l10n, Pace(PaceUnit.page, n), pages),
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _pages = v ?? _pages),
              ),
            const SizedBox(height: 8),
            Text(l10n.groupsStartDay, style: theme.textTheme.titleSmall),
            RadioGroup<bool>(
              groupValue: _tomorrow,
              onChanged: (v) => setState(() => _tomorrow = v ?? false),
              child: Column(
                children: [
                  RadioListTile(
                    value: false,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.groupsStartToday),
                  ),
                  RadioListTile(
                    value: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.groupsStartTomorrow),
                  ),
                ],
              ),
            ),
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
              : () {
                  final now = DateTime.now();
                  Navigator.pop<_CreateResult>(context, (
                    name: name,
                    me: me,
                    pace: _pace ?? Pace(PaceUnit.page, _pages),
                    start: DateTime(
                      now.year,
                      now.month,
                      now.day + (_tomorrow ? 1 : 0),
                    ),
                  ));
                },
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
    return PopupDialog(
      icon: Icons.login,
      color: SectionColors.groups,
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
