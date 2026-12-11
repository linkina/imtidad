import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../review/review_progress.dart';
import 'kfgqpc_document.dart';
import 'quran_repository.dart';
import 'sura_screen.dart';
import 'sura_names.dart';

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
          return ListenableBuilder(
            listenable: reviewProgress,
            builder: (context, _) {
              final validated = reviewProgress.validated(riwaya);
              final position = reviewProgress.position(riwaya);
              return ListView.separated(
                itemCount: quran.suras.length + 1,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LinearProgressIndicator(
                            value: validated.length / quran.suras.length,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.reviewProgress(validated.length),
                            textAlign: TextAlign.center,
                          ),
                          if (position != null) ...[
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              icon: const Icon(Icons.play_arrow),
                              label: Text(
                                l10n.resumeReview(
                                  suraName(position.sura),
                                  position.sura,
                                  position.verse,
                                ),
                              ),
                              onPressed: () => _open(
                                context,
                                quran.suras[position.sura - 1],
                                position.verse,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }
                  final sura = quran.suras[i - 1];
                  final done = validated.contains(sura.number);
                  return ListTile(
                    leading: CircleAvatar(child: Text('${sura.number}')),
                    title: Text(
                      sura.headers.first,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: riwaya.fontFamily,
                        fontSize: 22,
                      ),
                    ),
                    subtitle: Text(
                      '${l10n.versesCount(sura.verses.length)} · '
                      '${l10n.pageLabel(sura.verses.first.page)}',
                    ),
                    trailing: done
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : null,
                    onTap: () => _open(context, sura, null),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _open(BuildContext context, Sura sura, int? verse) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SuraScreen(riwaya: riwaya, sura: sura, initialVerse: verse),
      ),
    );
  }
}
