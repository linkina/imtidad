import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../firebase/review_sync.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';

/// Tableau admin : combien de testeurs ont validé chaque sourate.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.adminTitle),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.riwayaHafs),
              Tab(text: l10n.riwayaWarsh),
            ],
          ),
        ),
        body: FutureBuilder<List<TesterSummary>>(
          future: ReviewSync.instance!.testers(),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            final testers = snap.data;
            if (testers == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return TabBarView(
              children: [for (final r in Riwaya.values) _RiwayaTab(r, testers)],
            );
          },
        ),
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
