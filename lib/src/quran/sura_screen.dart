import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../review/review_progress.dart';
import '../review/tester_name_dialog.dart';
import 'kfgqpc_document.dart';
import 'quran_repository.dart';

/// Affichage d'une sourate pour la vérification visuelle du texte et des
/// signes. Chaque chaîne affichée vient telle quelle du document officiel.
/// Le testeur peut noter le verset atteint et valider la sourate.
class SuraScreen extends StatefulWidget {
  const SuraScreen({
    super.key,
    required this.riwaya,
    required this.sura,
    this.initialVerse,
  });

  final Riwaya riwaya;
  final Sura sura;
  final int? initialVerse;

  @override
  State<SuraScreen> createState() => _SuraScreenState();
}

class _SuraScreenState extends State<SuraScreen> {
  final _scroll = ScrollController();
  late final List<TapGestureRecognizer> _taps;

  @override
  void initState() {
    super.initState();
    _taps = [
      for (final v in widget.sura.verses)
        TapGestureRecognizer()..onTap = () => _markPosition(v.number),
    ];
    final target = widget.initialVerse;
    if (target != null && target > 1) {
      // Texte continu : on fait défiler à peu près jusqu'au verset.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final ratio = (target - 1) / widget.sura.verses.length;
        _scroll.jumpTo(_scroll.position.maxScrollExtent * ratio);
      });
    }
  }

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _markPosition(int verse) async {
    if (!await ensureTesterName(context)) return;
    await reviewProgress.setPosition(widget.riwaya, widget.sura.number, verse);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.positionSaved(verse))));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final riwaya = widget.riwaya;
    final sura = widget.sura;
    final style = TextStyle(
      fontFamily: riwaya.fontFamily,
      fontSize: 26,
      height: 2,
      color: Theme.of(context).colorScheme.onSurface,
    );
    return ListenableBuilder(
      listenable: reviewProgress,
      builder: (context, _) {
        final position = reviewProgress.position(riwaya);
        final validated = reviewProgress.isValidated(riwaya, sura.number);
        return Scaffold(
          appBar: AppBar(
            title: Text(
              sura.headers.first,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 24),
            ),
          ),
          body: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.tapVerseHint, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                for (final header in sura.headers.skip(1))
                  Text(
                    header,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: style,
                  ),
                Text.rich(
                  TextSpan(
                    children: [
                      for (var i = 0; i < sura.verses.length; i++)
                        TextSpan(
                          // Texte et marqueur de fin tels que dans le document.
                          text:
                              '${sura.verses[i].text}'
                              '${sura.verses[i].endMarker} ',
                          recognizer: _taps[i],
                          style:
                              position?.sura == sura.number &&
                                  position?.verse == sura.verses[i].number
                              ? const TextStyle(
                                  backgroundColor: Color(0x55C9A227),
                                )
                              : null,
                        ),
                    ],
                  ),
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  style: style,
                ),
                const SizedBox(height: 24),
                validated
                    ? OutlinedButton.icon(
                        icon: const Icon(Icons.check_circle),
                        label: Text(
                          '${l10n.suraValidated} · ${l10n.undoValidation}',
                        ),
                        onPressed: () => reviewProgress.setValidated(
                          riwaya,
                          sura.number,
                          false,
                        ),
                      )
                    : FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: Text(l10n.validateSura),
                        onPressed: () async {
                          if (!await ensureTesterName(context)) return;
                          await reviewProgress.setValidated(
                            riwaya,
                            sura.number,
                            true,
                          );
                          await reviewProgress.setPosition(
                            riwaya,
                            sura.number,
                            sura.verses.length,
                          );
                        },
                      ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}
