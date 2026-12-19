import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/hijri_date.dart';
import '../contact/contact_screen.dart';
import '../firebase/review_sync.dart';
import '../reports/reports.dart';
import 'admin_challenges_tab.dart';
import 'tester_code_dialog.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';

/// Tableau admin : combien de testeurs ont validé chaque sourate.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final _testers = ReviewSync.instance!.testers();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.adminTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.key_outlined),
              tooltip: l10n.adminTesterCode,
              onPressed: () => editTesterCode(context),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.riwayaHafs),
              Tab(text: l10n.riwayaWarsh),
              Tab(text: l10n.adminReports),
              Tab(text: l10n.adminMessages),
              Tab(text: l10n.adminChallenges),
            ],
            isScrollable: true,
          ),
        ),
        body: TabBarView(
          children: [
            for (final r in Riwaya.values)
              FutureBuilder<List<TesterSummary>>(
                future: _testers,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text('${snap.error}'));
                  }
                  final testers = snap.data;
                  if (testers == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _RiwayaTab(r, testers);
                },
              ),
            const _ReportsTab(),
            const _MessagesTab(),
            const AdminChallengesTab(),
          ],
        ),
      ),
    );
  }
}

/// Messages du formulaire « Nous contacter ».
class _MessagesTab extends StatefulWidget {
  const _MessagesTab();

  @override
  State<_MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<_MessagesTab> {
  late Future<List<Map<String, dynamic>>> _list = ContactMessages.latest();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _list,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final list = snap.data;
        if (list == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (list.isEmpty) return Center(child: Text(l10n.adminMessagesNone));
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _list = ContactMessages.latest());
            await _list;
          },
          child: ListView(
            children: [
              for (final m in list)
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(
                    [
                      ContactTopic.values
                              .where((t) => t.name == m['topic'])
                              .map((t) => topicLabel(l10n, t))
                              .firstOrNull ??
                          '${m['topic']}',
                      if ((m['email'] as String?)?.isNotEmpty ?? false)
                        m['email'],
                    ].join(' · '),
                    style: TextStyle(
                      decoration: m['status'] == 'done'
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: SelectableText(
                    [
                      '${m['message']}',
                      [
                        '${m['lang']}',
                        '${m['version']}',
                        if ((m['createdAt'] as Timestamp?)?.toDate()
                            case final d?)
                          latinDigits(DateFormat.yMd().add_Hm().format(d)),
                      ].join(' · '),
                    ].join('\n'),
                  ),
                  trailing: m['status'] == 'done'
                      ? const Icon(Icons.check)
                      : IconButton(
                          tooltip: l10n.adminReportDone,
                          icon: const Icon(Icons.check_circle_outline),
                          onPressed: () async {
                            await ContactMessages.setStatus(
                              m['id'] as String,
                              'done',
                            );
                            setState(() => _list = ContactMessages.latest());
                          },
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Signalements reçus, les plus récents d'abord.
class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  late Future<List<Map<String, dynamic>>> _reports = Reports.latest();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return FutureBuilder(
      future: _reports,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final list = snap.data;
        if (list == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (list.isEmpty) return Center(child: Text(l10n.adminReportsNone));
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _reports = Reports.latest());
            await _reports;
          },
          child: ListView(
            children: [for (final r in list) _tile(context, l10n, theme, r)],
          ),
        );
      },
    );
  }

  Widget _tile(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    Map<String, dynamic> r,
  ) {
    final reason = ReportReason.values
        .where((e) => e.name == r['reason'])
        .firstOrNull;
    final done = r['status'] == 'done';
    final date = (r['createdAt'] as Timestamp?)?.toDate();
    final extra = (r['extra'] as Map?)?.values.join(' · ');
    return ListTile(
      leading: Icon(switch (r['kind']) {
        'verse' => Icons.menu_book,
        'dhikr' => Icons.radio_button_checked,
        'quiz' => Icons.quiz_outlined,
        _ => Icons.person,
      }),
      title: Text(
        [
          r['target'],
          if (r['riwaya'] != null) r['riwaya'],
          if (extra != null && extra.isNotEmpty) extra,
        ].join(' · '),
        style: TextStyle(decoration: done ? TextDecoration.lineThrough : null),
      ),
      subtitle: Text(
        [
          reason?.label(l10n) ?? '${r['reason']}',
          if ((r['details'] as String?)?.isNotEmpty ?? false) r['details'],
          if (date != null) latinDigits(DateFormat.yMd().add_Hm().format(date)),
        ].join('\n'),
      ),
      isThreeLine: true,
      trailing: done
          ? const Icon(Icons.check)
          : IconButton(
              tooltip: l10n.adminReportDone,
              icon: const Icon(Icons.check_circle_outline),
              onPressed: () async {
                await Reports.setStatus(r['id'] as String, 'done');
                setState(() => _reports = Reports.latest());
              },
            ),
    );
  }
}

class _RiwayaTab extends StatelessWidget {
  const _RiwayaTab(this.riwaya, this.testers);

  final Riwaya riwaya;
  final List<TesterSummary> testers;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = testers
        .where(
          (t) => t.validated[riwaya]!.isNotEmpty || t.position[riwaya] != null,
        )
        .toList();
    if (active.isEmpty) return Center(child: Text(l10n.adminNoData));
    return FutureBuilder<QuranText>(
      future: quranRepository.load(riwaya),
      builder: (context, snap) {
        final quran = snap.data;
        if (quran == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          children: [
            ListTile(
              title: Text(
                l10n.adminTesters(active.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final t in active)
              ListTile(
                dense: true,
                leading: const Icon(Icons.person),
                title: Text(t.name),
                subtitle: Text(
                  l10n.adminTesterLine(
                    t.validated[riwaya]!.length,
                    t.position[riwaya] ?? '-',
                  ),
                ),
              ),
            const Divider(),
            for (final sura in quran.suras)
              ListTile(
                dense: true,
                leading: CircleAvatar(child: Text('${sura.number}')),
                title: Text(
                  sura.headers.first,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
                ),
                trailing: Text(
                  l10n.adminSuraValidatedBy(
                    active
                        .where(
                          (t) => t.validated[riwaya]!.contains(sura.number),
                        )
                        .length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
