import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/text_tools.dart';
import '../quran/sura_names.dart';

List<String> _keys(List<String> texts) => [for (final t in texts) searchKey(t)];

final _keyCache = <Riwaya, Future<List<String>>>{};

/// Clés de recherche (lettres de base) de chaque verset, calculées une fois.
Future<List<String>> searchKeys(Riwaya riwaya, QuranText text) =>
    _keyCache.putIfAbsent(
      riwaya,
      () => compute(_keys, [for (final v in text.allVerses) v.text]),
    );

/// Index des versets dont les lettres contiennent celles de [query].
List<int> searchVerses(List<String> keys, String query, {int limit = 300}) {
  final q = searchKey(query);
  if (q.isEmpty) return const [];
  final result = <int>[];
  for (var i = 0; i < keys.length && result.length < limit; i++) {
    if (keys[i].contains(q)) result.add(i);
  }
  return result;
}

/// Recherche d'un mot ; renvoie l'index du verset choisi.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final Future<List<String>> _keys = searchKeys(
    widget.riwaya,
    widget.text,
  );
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textDirection: TextDirection.rtl,
          style: const TextStyle(color: Colors.white, fontSize: 18),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            hintStyle: const TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
          onChanged: (q) => setState(() => _query = q),
        ),
      ),
      body: FutureBuilder(
        future: _keys,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return Center(child: Text(l10n.loading));
          if (searchKey(_query).length < 2) {
            return Center(child: Text(l10n.searchHelp));
          }
          final results = searchVerses(snapshot.data!, _query);
          if (results.isEmpty) return Center(child: Text(l10n.searchNone));
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(l10n.searchResults(results.length)),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, k) {
                    final v = widget.text.allVerses[results[k]];
                    return ListTile(
                      title: Text(
                        v.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: widget.riwaya.fontFamily,
                          fontSize: 20,
                          height: 1.7,
                        ),
                      ),
                      subtitle: Text(
                        '${l10n.verseRef(suraName(v.sura), v.sura, v.number)} · '
                        '${l10n.pageLabel(v.page)}',
                      ),
                      onTap: () => Navigator.pop(context, results[k]),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
