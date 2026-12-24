import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/sura_names.dart';
import 'audio_downloads.dart';
import 'recitation.dart';
import 'recitation_player.dart';

/// Lance une écoute. L'app ne lit jamais en ligne : si une sourate du
/// passage n'est pas encore sur le téléphone, on propose d'abord de la
/// télécharger (sourate par sourate). Renvoie true si l'écoute a démarré.
Future<bool> startRecitation(
  BuildContext context,
  PlaybackPlan plan,
  Reciter reciter,
  QuranText text,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final dl = AudioDownloads.instance;
  final indexes = [for (var i = plan.from; i <= plan.to; i++) i];
  final missing = await dl.missingSuras(reciter, text, indexes);
  if (missing.isNotEmpty) {
    if (!context.mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          _DownloadDialog(reciter: reciter, text: text, suras: missing),
    );
    if (ok != true) return false;
  }
  final player = RecitationPlayer.instance;
  player.onFailure = () => messenger?.showSnackBar(
    SnackBar(
      content: Text(
        player.lastError == null
            ? l10n.audioUnreadable
            : '${l10n.audioUnreadable} (${player.lastError})',
      ),
      action: SnackBarAction(
        label: l10n.audioDelete,
        onPressed: () async {
          for (final s in {for (final i in indexes) text.allVerses[i].sura}) {
            await dl.deleteSura(reciter, text.suras[s - 1]);
          }
        },
      ),
    ),
  );
  return player.play(
    plan,
    reciter,
    text,
    title: (i) {
      final v = text.allVerses[i];
      return '${suraName(v.sura)} · ${v.number}';
    },
  );
}

/// Demande de téléchargement, avec l'avancement.
class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({
    required this.reciter,
    required this.text,
    required this.suras,
  });

  final Reciter reciter;
  final QuranText text;
  final List<Sura> suras;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  bool _busy = false;
  bool _all = false;
  bool _stopped = false;
  int _done = 0;
  String? _error;

  Future<void> _download({required bool all}) async {
    final dl = AudioDownloads.instance;
    setState(() {
      _busy = true;
      _all = all;
      _error = null;
    });
    try {
      if (all) {
        await dl.downloadQuran(widget.reciter, widget.text);
        if (_stopped) {
          if (mounted) Navigator.of(context).pop(false);
          return;
        }
      }
      for (final s in widget.suras) {
        if (!all) await dl.downloadSura(widget.reciter, s);
        if (!await dl.hasSura(widget.reciter, s)) {
          throw StateError('sourate incomplète');
        }
        if (mounted) setState(() => _done++);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      // L'erreur reste dans la fenêtre (un message en bas de l'écran était
      // caché par le panneau d'écoute) et on peut réessayer.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _stopped = false;
        _done = 0;
        _error = AudioDownloads.errorReason(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = widget.suras.map((s) => suraName(s.number)).join('، ');
    return PopupDialog(
      icon: Icons.download,
      title: Text(l10n.audioNeedDownloadTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.audioNeedDownload(names)),
          const SizedBox(height: 8),
          Text(l10n.audioQuranSize),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '${l10n.audioDownloadError} ($_error)',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (!_busy)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(l10n.audioDownloadQuran),
                onPressed: () => _download(all: true),
              ),
            ),
          if (_busy)
            ListenableBuilder(
              listenable: AudioDownloads.instance,
              builder: (context, _) {
                final p = AudioDownloads.instance.progress;
                final value = _all
                    ? p
                    : ((_done + p) / widget.suras.length).clamp(0.0, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      LinearProgressIndicator(value: value),
                      if (_all) Text('${(value * 100).floor()} %'),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      actions: [
        if (_busy && _all)
          TextButton(
            onPressed: _stopped
                ? null
                : () {
                    setState(() => _stopped = true);
                    AudioDownloads.instance.cancelDownload();
                  },
            child: Text(l10n.soundStop),
          )
        else ...[
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _busy ? null : () => _download(all: false),
            child: Text(l10n.audioDownloadAction),
          ),
        ],
      ],
    );
  }
}
