import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../quran/quran_repository.dart';
import 'recitation.dart';

/// Dernier récitateur choisi pour chaque riwaya (gardé sur le téléphone).
class ReciterPrefs {
  ReciterPrefs._();

  static String _key(Riwaya r) => 'audio.reciter.${r.name}';

  /// Récitateur choisi la dernière fois, sinon le premier de la liste.
  static Future<Reciter> load(Riwaya riwaya, List<Reciter> available) async {
    final id = (await SharedPreferences.getInstance()).getString(_key(riwaya));
    return available.firstWhere(
      (r) => r.id == id,
      orElse: () => available.first,
    );
  }

  static Future<void> save(Reciter r) async =>
      (await SharedPreferences.getInstance()).setString(_key(r.riwaya), r.id);
}

/// Ligne « Récitateur » : touche pour choisir dans la liste (avec recherche).
class ReciterTile extends StatelessWidget {
  const ReciterTile({
    super.key,
    required this.reciters,
    required this.selected,
    required this.onChanged,
  });

  final List<Reciter> reciters;
  final Reciter selected;
  final ValueChanged<Reciter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return ListTile(
      title: Text(l10n.audioReciter),
      subtitle: Text(selected.displayName(lang)),
      trailing: reciters.length > 1 ? const Icon(Icons.expand_more) : null,
      onTap: reciters.length < 2
          ? null
          : () async {
              final r = await showPopupSheet<Reciter>(
                context,
                icon: Icons.record_voice_over_outlined,
                title: l10n.audioReciter,
                builder: (context) =>
                    _ReciterList(reciters: reciters, selected: selected),
              );
              if (r != null) {
                await ReciterPrefs.save(r);
                onChanged(r);
              }
            },
    );
  }
}

class _ReciterList extends StatefulWidget {
  const _ReciterList({required this.reciters, required this.selected});

  final List<Reciter> reciters;
  final Reciter selected;

  @override
  State<_ReciterList> createState() => _ReciterListState();
}

class _ReciterListState extends State<_ReciterList> {
  String _query = '';

  /// Lettres de base pour chercher sans tenir compte des formes d'alif,
  /// des voyelles ni des majuscules.
  static String _fold(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final q = _fold(_query.trim());
    final list = [
      for (final r in widget.reciters)
        if (q.isEmpty ||
            _fold(r.nameAr).contains(q) ||
            _fold(r.nameLatin).contains(q))
          r,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                autofocus: false,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.audioReciterSearch,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final r = list[i];
                  final other = lang == 'ar' ? r.nameLatin : r.nameAr;
                  return ListTile(
                    title: Text(r.displayName(lang)),
                    subtitle: Text(other),
                    trailing: r == widget.selected
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => Navigator.of(context).pop(r),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
