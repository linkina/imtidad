import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'bookmarks.dart';

/// Liste des marque-pages ; renvoie l'index du verset choisi.
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookmarks)),
      body: ListenableBuilder(
        listenable: bookmarkStore,
        builder: (context, _) {
          final items = bookmarkStore.forRiwaya(riwaya);
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.bookmarksEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final b = items[i];
              final index = text.indexOf(b.sura, b.verse);
              final v = text.allVerses[index];
              return ListTile(
                leading: const Icon(Icons.bookmark),
                title: Text(
                  v.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
                ),
                subtitle: Text(
                  '${l10n.verseRef(v.sura, v.number)} · '
                  '${l10n.pageLabel(v.page)}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.bookmarkRemove,
                  onPressed: () =>
                      bookmarkStore.toggle(riwaya, b.sura, b.verse),
                ),
                onTap: () => Navigator.pop(context, index),
              );
            },
          );
        },
      ),
    );
  }
}
