import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'bookmarks.dart';
import '../quran/sura_names.dart';

/// Liste des marque-pages (ou des versets aimés avec [liked]) ;
/// renvoie l'index du verset choisi.
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({
    super.key,
    required this.riwaya,
    required this.text,
    this.liked = false,
  });

  final Riwaya riwaya;
  final QuranText text;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = liked ? likedStore : bookmarkStore;
    return Scaffold(
      appBar: AppBar(title: Text(liked ? l10n.likedVerses : l10n.bookmarks)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final items = store.forRiwaya(riwaya);
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  liked ? l10n.likedEmpty : l10n.bookmarksEmpty,
                  textAlign: TextAlign.center,
                ),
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
                leading: Icon(liked ? Icons.favorite : Icons.bookmark),
                title: Text(
                  v.text,
                  maxLines: liked ? null : 2,
                  overflow: liked ? null : TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
                ),
                subtitle: Text(
                  '${l10n.verseRef(suraName(v.sura), v.sura, v.number)} · '
                  '${l10n.pageLabel(v.page)}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: liked ? l10n.unlike : l10n.bookmarkRemove,
                  onPressed: () => store.toggle(riwaya, b.sura, b.verse),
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
