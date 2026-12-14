import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';

/// Aller à une sourate, un juz', un hizb, une page ou un verset.
/// Renvoie l'index global du verset choisi.
Future<int?> showGoToSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  QuranDivisions? divisions,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.85,
    child: _GoToSheet(riwaya: riwaya, text: text, divisions: divisions),
  ),
);

class _GoToSheet extends StatelessWidget {
  const _GoToSheet({
    required this.riwaya,
    required this.text,
    required this.divisions,
  });

  final Riwaya riwaya;
  final QuranText text;
  final QuranDivisions? divisions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = divisions;
    final tabs = <(String, Widget)>[
      (l10n.goToSura, _suraList(context)),
      if (d != null)
        (l10n.goToJuz, _divisionList(context, d.juzStarts, l10n.juzLabel)),
      if (d != null)
        (l10n.goToHizb, _divisionList(context, d.hizbStarts, l10n.hizbLabel)),
      (l10n.goToPage, _PageForm(text: text)),
      (l10n.goToVerse, _VerseForm(riwaya: riwaya, text: text)),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
          if (d == null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                l10n.warshDivisionsPending,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
        ],
      ),
    );
  }

  Widget _suraList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView.builder(
      itemCount: text.suras.length,
      itemBuilder: (context, i) {
        final s = text.suras[i];
        return ListTile(
          leading: CircleAvatar(child: Text('${s.number}')),
          title: Text(
            s.headers.isNotEmpty ? s.headers.first : '${s.number}',
            style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
            textDirection: TextDirection.rtl,
          ),
          subtitle: Text(
            '${l10n.versesCount(s.verses.length)} · '
            '${l10n.pageLabel(s.verses.first.page)}',
          ),
          onTap: () => Navigator.pop(context, text.indexOf(s.number, 1)),
        );
      },
    );
  }

  Widget _divisionList(
    BuildContext context,
    List<int> starts,
    String Function(int) label,
  ) {
    final l10n = AppLocalizations.of(context);
    return ListView.builder(
      itemCount: starts.length,
      itemBuilder: (context, i) {
        final v = text.allVerses[starts[i]];
        return ListTile(
          title: Text(label(i + 1)),
          subtitle: Text(
            '${l10n.verseRef(suraName(v.sura), v.sura, v.number)} · ${l10n.pageLabel(v.page)}',
          ),
          onTap: () => Navigator.pop(context, starts[i]),
        );
      },
    );
  }
}

class _PageForm extends StatefulWidget {
  const _PageForm({required this.text});

  final QuranText text;

  @override
  State<_PageForm> createState() => _PageFormState();
}

class _PageFormState extends State<_PageForm> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go() {
    final p = int.tryParse(_controller.text);
    if (p == null || p < 1 || p > widget.text.pageCount) return;
    var index = widget.text.firstIndexOnPage(p);
    if (index >= widget.text.allVerses.length) index--;
    Navigator.pop(context, index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l10n.pageRange(widget.text.pageCount),
            ),
            onSubmitted: (_) => _go(),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _go, child: Text(l10n.ok)),
        ],
      ),
    );
  }
}

/// Choix d'une sourate et d'un numéro de verset (réutilisé par la saisie
/// manuelle du wird).
class VersePicker extends StatelessWidget {
  const VersePicker({
    super.key,
    required this.riwaya,
    required this.text,
    required this.sura,
    required this.verse,
    required this.onChanged,
    this.min,
  });

  final Riwaya riwaya;
  final QuranText text;
  final int sura;
  final int verse;
  final void Function(int sura, int verse) onChanged;

  /// Premier verset proposé (sourate, verset) : rien avant n'est listé,
  /// pour la fin d'un passage qui commence là.
  final (int, int)? min;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = text.suras[sura - 1].verses.length;
    final minSura = min?.$1 ?? 1;
    final minVerse = min != null && sura == min!.$1 ? min!.$2 : 1;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButton<int>(
            isExpanded: true,
            value: sura,
            items: [
              for (final s in text.suras)
                if (s.number >= minSura)
                  DropdownMenuItem(
                    value: s.number,
                    child: Text(
                      '${s.number}. '
                      '${s.headers.isNotEmpty ? s.headers.first : ''}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: riwaya.fontFamily),
                    ),
                  ),
            ],
            onChanged: (s) => s == null
                ? null
                : onChanged(s, min != null && s == min!.$1 ? min!.$2 : 1),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: DropdownButton<int>(
            isExpanded: true,
            value: verse.clamp(minVerse, count),
            items: [
              for (var v = minVerse; v <= count; v++)
                DropdownMenuItem(value: v, child: Text(l10n.verseNumber(v))),
            ],
            onChanged: (v) => v == null ? null : onChanged(sura, v),
          ),
        ),
      ],
    );
  }
}

class _VerseForm extends StatefulWidget {
  const _VerseForm({required this.riwaya, required this.text});

  final Riwaya riwaya;
  final QuranText text;

  @override
  State<_VerseForm> createState() => _VerseFormState();
}

class _VerseFormState extends State<_VerseForm> {
  int _sura = 1;
  int _verse = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          VersePicker(
            riwaya: widget.riwaya,
            text: widget.text,
            sura: _sura,
            verse: _verse,
            onChanged: (s, v) => setState(() {
              _sura = s;
              _verse = v;
            }),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, widget.text.indexOf(_sura, _verse)),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
}
