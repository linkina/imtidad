import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../quran/divisions.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';

/// Aller à une sourate, un juz', un hizb, un thumn, une page ou un verset.
/// Renvoie l'index global du verset choisi.
Future<int?> showGoToSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  QuranDivisions? divisions,
}) async => (await _showSheet(context, riwaya, text, divisions))?.$1;

/// Choisir un passage : une sourate, entière ou du verset… au verset…, un
/// juz', un hizb, un thumn ou une page. Renvoie les index globaux du premier
/// et du dernier verset.
Future<(int, int)?> showPassageSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  QuranDivisions? divisions,
}) => _showSheet(context, riwaya, text, divisions, passage: true);

Future<(int, int)?> _showSheet(
  BuildContext context,
  Riwaya riwaya,
  QuranText text,
  QuranDivisions? divisions, {
  bool passage = false,
}) => showPopupSheet<(int, int)>(
  context,
  title: passage
      ? AppLocalizations.of(context).hifzChooseOther
      : AppLocalizations.of(context).goTo,
  heightFactor: 0.9,
  builder: (context) => _GoToSheet(
    riwaya: riwaya,
    text: text,
    divisions: divisions,
    passage: passage,
  ),
);

/// Choisir une sourate et ses versets seulement, pour noter ce qui est
/// mémorisé ou révisé : rien n'est validé d'un seul appui.
Future<(int, int)?> showSuraVersesSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  required String title,
}) => showPopupSheet<(int, int)>(
  context,
  title: title,
  heightFactor: 0.9,
  builder: (context) => _SuraPassages(
    riwaya: riwaya,
    text: text,
    action: AppLocalizations.of(context).ok,
  ),
);

class _GoToSheet extends StatelessWidget {
  const _GoToSheet({
    required this.riwaya,
    required this.text,
    required this.divisions,
    required this.passage,
  });

  final Riwaya riwaya;
  final QuranText text;
  final QuranDivisions? divisions;

  /// Choix d'un passage (premier et dernier verset), pas d'une position.
  final bool passage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = divisions;
    final tabs = <(String, Widget)>[
      passage
          ? (
              l10n.passageVerses,
              _SuraPassages(
                riwaya: riwaya,
                text: text,
                action: l10n.startLabel,
              ),
            )
          : (l10n.goToSura, _suraList(context)),
      if (d != null)
        (l10n.goToJuz, _divisionList(context, d.juzStarts, l10n.juzLabel)),
      if (d != null)
        (l10n.goToHizb, _divisionList(context, d.hizbStarts, l10n.hizbLabel)),
      // Le texte officiel Hafs ne marque que les quarts de hizb.
      if (d != null)
        d.eighthStarts != null
            ? (
                l10n.goToThumn,
                _hizbPartList(context, d.eighthStarts!, l10n.thumnLabel),
              )
            : (
                l10n.goToQuarter,
                _hizbPartList(context, d.quarterStarts, l10n.quarterLabel),
              ),
      (l10n.goToPage, _PageForm(text: text)),
      if (!passage) (l10n.goToVerse, _VerseForm(riwaya: riwaya, text: text)),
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

  Widget _suraList(BuildContext context) => ListView.builder(
    itemCount: text.suras.length,
    itemBuilder: (context, i) {
      final s = text.suras[i];
      return _SuraTile(
        riwaya: riwaya,
        sura: s,
        onTap: () {
          final first = text.indexOf(s.number, 1);
          Navigator.pop(context, (first, first));
        },
      );
    },
  );

  Widget _divisionList(
    BuildContext context,
    List<int> starts,
    String Function(int) label,
  ) {
    return ListView.builder(
      itemCount: starts.length,
      itemBuilder: (context, i) =>
          _divisionTile(context, starts, i, label(i + 1)),
    );
  }

  /// Une division : elle va jusqu'au verset avant la suivante.
  Widget _divisionTile(
    BuildContext context,
    List<int> starts,
    int i,
    String title, {
    EdgeInsetsGeometry? padding,
  }) {
    final next = i + 1 < starts.length ? starts[i + 1] : text.allVerses.length;
    return ListTile(
      contentPadding: padding,
      title: Text(title),
      subtitle: Text(_place(context, starts[i])),
      onTap: () => Navigator.pop(context, (starts[i], next - 1)),
    );
  }

  String _place(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    final v = text.allVerses[index];
    return '${l10n.verseRef(suraName(v.sura), v.sura, v.number)} · '
        '${l10n.pageLabel(v.page)}';
  }

  /// Les parties (thumn ou quarts) rangées par hizb : toucher un hizb
  /// l'ouvre, une liste de 480 lignes serait trop longue à parcourir.
  Widget _hizbPartList(
    BuildContext context,
    List<int> starts,
    String Function(int) label,
  ) {
    final l10n = AppLocalizations.of(context);
    final perHizb = starts.length ~/ 60;
    return ListView.builder(
      itemCount: 60,
      itemBuilder: (context, h) => ExpansionTile(
        key: PageStorageKey('hizb-$h'),
        title: Text(l10n.hizbLabel(h + 1)),
        subtitle: Text(_place(context, starts[h * perHizb])),
        children: [
          for (var k = 0; k < perHizb; k++)
            _divisionTile(
              context,
              starts,
              h * perHizb + k,
              label(k + 1),
              padding: const EdgeInsetsDirectional.only(start: 32, end: 16),
            ),
        ],
      ),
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
    final count = widget.text.versesOnPage(p).length;
    Navigator.pop(context, (index, count == 0 ? index : index + count - 1));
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
            onPressed: () {
              final index = widget.text.indexOf(_sura, _verse);
              Navigator.pop(context, (index, index));
            },
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
}

/// Choix d'un passage, du verset… au verset…, en index globaux.
class PassagePicker extends StatelessWidget {
  const PassagePicker({
    super.key,
    required this.riwaya,
    required this.text,
    required this.passage,
    required this.onChanged,
  });

  final Riwaya riwaya;
  final QuranText text;
  final (int, int) passage;
  final ValueChanged<(int, int)> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final from = text.allVerses[passage.$1], to = text.allVerses[passage.$2];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.hifzFromVerse),
        VersePicker(
          riwaya: riwaya,
          text: text,
          sura: from.sura,
          verse: from.number,
          onChanged: (s, v) {
            final a = text.indexOf(s, v);
            // Une fin devenue impossible passe à la fin de la sourate.
            onChanged((
              a,
              passage.$2 < a
                  ? text.indexOf(s, text.suras[s - 1].verses.length)
                  : passage.$2,
            ));
          },
        ),
        const SizedBox(height: 12),
        Text(l10n.hifzToVerse),
        VersePicker(
          riwaya: riwaya,
          text: text,
          sura: to.sura,
          verse: to.number,
          min: (from.sura, from.number),
          onChanged: (s, v) => onChanged((passage.$1, text.indexOf(s, v))),
        ),
      ],
    );
  }
}

class _SuraTile extends StatelessWidget {
  const _SuraTile({
    required this.riwaya,
    required this.sura,
    required this.onTap,
    this.trailing,
  });

  final Riwaya riwaya;
  final Sura sura;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: CircleAvatar(child: Text('${sura.number}')),
      title: Text(
        sura.headers.isNotEmpty ? sura.headers.first : '${sura.number}',
        style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 20),
        textDirection: TextDirection.rtl,
      ),
      subtitle: Text(
        '${l10n.versesCount(sura.verses.length)} · '
        '${l10n.pageLabel(sura.verses.first.page)}',
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

/// « De la aya… à la aya… », sur une seule ligne, dans les versets [first] à
/// [last] (index globaux) d'une même sourate.
class VerseRangePicker extends StatelessWidget {
  const VerseRangePicker({
    super.key,
    required this.text,
    required this.first,
    required this.last,
    required this.passage,
    required this.onChanged,
  });

  final QuranText text;
  final int first;
  final int last;
  final (int, int) passage;
  final ValueChanged<(int, int)> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget menu(int value, int from, ValueChanged<int> choose) => Expanded(
      child: DropdownButton<int>(
        isExpanded: true,
        value: value,
        items: [
          for (var i = from; i <= last; i++)
            DropdownMenuItem(
              value: i,
              child: Text(
                l10n.verseNumber(text.allVerses[i].number),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (i) => i == null ? null : choose(i),
      ),
    );
    return Row(
      children: [
        Text(l10n.passageFrom),
        const SizedBox(width: 8),
        menu(
          passage.$1,
          first,
          // Une fin devenue impossible passe au dernier verset.
          (a) => onChanged((a, passage.$2 < a ? last : passage.$2)),
        ),
        const SizedBox(width: 16),
        Text(l10n.passageTo),
        const SizedBox(width: 8),
        menu(passage.$2, passage.$1, (b) => onChanged((passage.$1, b))),
      ],
    );
  }
}

/// La sourate et ses versets au même endroit : toucher une sourate l'ouvre
/// et propose toute la sourate, à raccourcir avant de commencer.
class _SuraPassages extends StatefulWidget {
  const _SuraPassages({
    required this.riwaya,
    required this.text,
    required this.action,
  });

  final Riwaya riwaya;
  final QuranText text;

  /// Libellé du bouton qui valide le passage.
  final String action;

  @override
  State<_SuraPassages> createState() => _SuraPassagesState();
}

class _SuraPassagesState extends State<_SuraPassages>
    with AutomaticKeepAliveClientMixin {
  final _openKey = GlobalKey();

  /// Sourate ouverte et versets choisis (index globaux).
  int? _open;
  (int, int) _passage = (0, 0);

  @override
  bool get wantKeepAlive => true;

  void _toggle(Sura s) {
    if (_open == s.number) {
      setState(() => _open = null);
      return;
    }
    final first = widget.text.indexOf(s.number, 1);
    setState(() {
      _open = s.number;
      _passage = (first, first + s.verses.length - 1);
    });
    // Une sourate du bas de l'écran s'ouvrirait hors de vue.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final opened = _openKey.currentContext;
      if (opened == null) return;
      Scrollable.ensureVisible(
        opened,
        duration: const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView.builder(
      itemCount: widget.text.suras.length,
      itemBuilder: (context, i) {
        final s = widget.text.suras[i];
        final open = _open == s.number;
        return Column(
          key: open ? _openKey : null,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SuraTile(
              riwaya: widget.riwaya,
              sura: s,
              trailing: Icon(open ? Icons.expand_less : Icons.expand_more),
              onTap: () => _toggle(s),
            ),
            if (open) _verses(context, s),
          ],
        );
      },
    );
  }

  Widget _verses(BuildContext context, Sura s) {
    final text = widget.text;
    final first = text.indexOf(s.number, 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VerseRangePicker(
            text: text,
            first: first,
            last: first + s.verses.length - 1,
            passage: _passage,
            onChanged: (p) => setState(() => _passage = p),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _passage),
              child: Text(widget.action),
            ),
          ),
        ],
      ),
    );
  }
}
