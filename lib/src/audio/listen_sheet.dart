import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import 'audio_downloads.dart';
import 'listen_flow.dart';
import 'recitation.dart';
import 'recitation_player.dart';
import 'reciter_picker.dart';

/// Ouvre les réglages d'écoute à partir du verset [start] (index global),
/// jusqu'à la fin de sa sourate par défaut.
Future<void> showListenSheet(
  BuildContext context, {
  required Riwaya riwaya,
  required QuranText text,
  required int start,
  int? end,
  List<ListenRange> ranges = const [],
  String? title,
}) async {
  final l10n = AppLocalizations.of(context);
  final available = recitersFor(riwaya);
  if (available.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.headphones),
        title: Text(l10n.audioTitle),
        content: Text(l10n.audioNoSource),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    );
    return;
  }
  final v = text.allVerses[start];
  final sura = text.suras[v.sura - 1];
  final suraEnd =
      text.indexOf(sura.number, sura.verses.first.number) +
      sura.verses.length -
      1;
  final preferred = await ReciterPrefs.load(riwaya, available);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _ListenSheet(
      text: text,
      reciters: available,
      reciter: preferred,
      first: [
        text.indexOf(sura.number, sura.verses.first.number),
        for (final r in ranges) r.from,
      ].reduce(min),
      last: [suraEnd, for (final r in ranges) r.to].reduce(max),
      plan: PlaybackPlan(from: start, to: end ?? suraEnd),
      ranges: ranges,
      title: title,
    ),
  );
}

/// Passage proposé en un geste dans les réglages d'écoute (« Cette page »,
/// « Jusqu'à la fin de la sourate »…).
class ListenRange {
  const ListenRange(this.label, this.from, this.to);

  final String label;
  final int from, to;
}

class _ListenSheet extends StatefulWidget {
  const _ListenSheet({
    required this.text,
    required this.reciters,
    required this.reciter,
    required this.first,
    required this.last,
    required this.plan,
    this.ranges = const [],
    this.title,
  });

  final QuranText text;
  final List<ListenRange> ranges;
  final String? title;
  final List<Reciter> reciters;
  final Reciter reciter;

  /// Bornes de la sourate (index globaux).
  final int first, last;
  final PlaybackPlan plan;

  @override
  State<_ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends State<_ListenSheet> {
  late PlaybackPlan _plan = widget.plan;
  late Reciter _reciter = widget.reciter;

  /// Les bornes couvrent plusieurs sourates (page à cheval) : le numéro
  /// du verset est précédé de celui de la sourate.
  late final bool _multiSura =
      widget.text.allVerses[widget.first].sura !=
      widget.text.allVerses[widget.last].sura;

  String _number(int index) {
    final v = widget.text.allVerses[index];
    return _multiSura ? '${v.sura}:${v.number}' : '${v.number}';
  }

  Widget _stepper(String label, int value, ValueChanged<int> onChanged) {
    return ListTile(
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 32,
            child: Text(
              '×$value',
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: value < 10 ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }

  Widget _verseDropdown(int value, int min, int max, ValueChanged<int> f) {
    return DropdownButton<int>(
      value: value,
      items: [
        for (var i = min; i <= max; i++)
          DropdownMenuItem(
            value: i,
            child: Text(_number(i), textDirection: TextDirection.ltr),
          ),
      ],
      onChanged: (i) => i == null ? null : f(i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sura = widget.text.allVerses[_plan.from].sura;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                '${l10n.audioTitle} · ${widget.title ?? suraName(sura)}',
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (widget.ranges.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final r in widget.ranges)
                      ChoiceChip(
                        label: Text(r.label),
                        selected: _plan.from == r.from && _plan.to == r.to,
                        onSelected: (_) => setState(
                          () => _plan = _plan.copyWith(from: r.from, to: r.to),
                        ),
                      ),
                  ],
                ),
              ),
            ReciterTile(
              reciters: widget.reciters,
              selected: _reciter,
              onChanged: (r) => setState(() => _reciter = r),
            ),
            ListTile(
              title: Text(l10n.audioRange),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _verseDropdown(
                    _plan.from,
                    widget.first,
                    _plan.to,
                    (i) => setState(() => _plan = _plan.copyWith(from: i)),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('→'),
                  ),
                  _verseDropdown(
                    _plan.to,
                    _plan.from,
                    widget.last,
                    (i) => setState(() => _plan = _plan.copyWith(to: i)),
                  ),
                ],
              ),
            ),
            _stepper(
              l10n.audioVerseRepeat,
              _plan.verseRepeat,
              (n) => setState(() => _plan = _plan.copyWith(verseRepeat: n)),
            ),
            _stepper(
              l10n.audioRangeRepeat,
              _plan.rangeRepeat,
              (n) => setState(() => _plan = _plan.copyWith(rangeRepeat: n)),
            ),
            ListTile(
              title: Text(l10n.audioPause),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (final s in [0, 1, 2, 3, 5])
                      ButtonSegment(value: s, label: Text('$s s')),
                  ],
                  selected: {_plan.pause.inSeconds},
                  onSelectionChanged: (s) => setState(
                    () => _plan = _plan.copyWith(
                      pause: Duration(seconds: s.first),
                    ),
                  ),
                ),
              ),
            ),
            ListTile(
              title: Text(l10n.audioSpeed),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SpeedSelector(
                  value: _plan.speed,
                  onChanged: (s) =>
                      setState(() => _plan = _plan.copyWith(speed: s)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.play_arrow),
                label: Text(l10n.audioPlay),
                onPressed: () async {
                  final started = await startRecitation(
                    context,
                    _plan,
                    _reciter,
                    widget.text,
                  );
                  if (started && context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
            if (AudioDownloads.supported)
              _OfflineTile(
                reciter: _reciter,
                sura: widget.text.suras[sura - 1],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                _reciter.credit,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Téléchargement de la sourate pour écouter hors ligne.
class _OfflineTile extends StatelessWidget {
  const _OfflineTile({required this.reciter, required this.sura});

  final Reciter reciter;
  final Sura sura;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dl = AudioDownloads.instance;
    return ListenableBuilder(
      listenable: dl,
      builder: (context, _) => FutureBuilder(
        future: Future.wait([dl.hasSura(reciter, sura), dl.usedBytes()]),
        builder: (context, snap) {
          final has = snap.data?[0] == true;
          final bytes = (snap.data?[1] as int?) ?? 0;
          final busy = dl.downloading == '${reciter.id}:${sura.number}';
          final used = l10n.audioUsed(
            (bytes / (1024 * 1024)).toStringAsFixed(1),
          );
          return ListTile(
            leading: Icon(
              has ? Icons.offline_pin : Icons.download_outlined,
              color: has ? SectionColors.wird : null,
            ),
            title: Text(has ? l10n.audioOffline : l10n.audioDownloadSura),
            subtitle: busy
                ? LinearProgressIndicator(value: dl.progress)
                : Text(used),
            trailing: busy
                ? null
                : has
                ? IconButton(
                    tooltip: l10n.audioDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => dl.deleteSura(reciter, sura),
                  )
                : IconButton(
                    tooltip: l10n.audioDownloadSura,
                    icon: const Icon(Icons.download),
                    onPressed: dl.downloading != null
                        ? null
                        : () async {
                            try {
                              await dl.downloadSura(reciter, sura);
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${l10n.audioDownloadError} '
                                      '(${AudioDownloads.errorReason(e)})',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                  ),
          );
        },
      ),
    );
  }
}

class SpeedSelector extends StatelessWidget {
  const SpeedSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const speeds = [0.75, 1.0, 1.25];

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<double>(
    showSelectedIcon: false,
    segments: [
      for (final s in speeds)
        ButtonSegment(
          value: s,
          label: Text('×${s.toString().replaceAll('.0', '')}'),
        ),
    ],
    selected: {value},
    onSelectionChanged: (s) => onChanged(s.first),
  );
}

/// Barre de lecture : verset en cours, répétition, pause/lecture, arrêt.
class RecitationBar extends StatelessWidget {
  const RecitationBar({super.key, required this.text});

  final QuranText text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final player = RecitationPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final plan = player.plan;
        if (plan == null) return const SizedBox.shrink();
        final i = player.currentVerse ?? plan.from;
        final v = text.allVerses[i];
        return Material(
          color: SectionColors.wird.withValues(alpha: 0.14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.headphones, color: SectionColors.wird),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    plan.verseRepeat > 1
                        ? l10n.audioNowRepeat(
                            v.number,
                            player.repetition,
                            plan.verseRepeat,
                          )
                        : l10n.audioNow(v.number),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
                  onPressed: player.toggle,
                ),
                IconButton(
                  icon: const Icon(Icons.stop),
                  onPressed: player.stop,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
