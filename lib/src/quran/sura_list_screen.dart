import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'kfgqpc_document.dart';
import 'quran_repository.dart';
import 'sura_screen.dart';

/// Liste des sourates d'une riwaya. Les titres sont ceux du document officiel.
class SuraListScreen extends StatelessWidget {
  const SuraListScreen({super.key, required this.riwaya});

  final Riwaya riwaya;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = riwaya == Riwaya.hafs ? l10n.riwayaHafs : l10n.riwayaWarsh;
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: FutureBuilder<QuranText>(
        future: quranRepository.load(riwaya),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(l10n.loadError));
          }
          final quran = snapshot.data;
          if (quran == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(l10n.loading),
                ],
              ),
            );
          }
          return ListView.separated(
            itemCount: quran.suras.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final sura = quran.suras[i];
              return ListTile(
                leading: CircleAvatar(child: Text('${sura.number}')),
                title: Text(
                  sura.headers.first,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 22),
                ),
                subtitle: Text(
                  '${l10n.versesCount(sura.verses.length)} · '
                  '${l10n.pageLabel(sura.verses.first.page)}',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SuraScreen(riwaya: riwaya, sura: sura),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
