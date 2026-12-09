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
  final _keys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    final target = widget.initialVerse;
    if (target != null && target > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[target]?.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx);
      });
    }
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
      color: Colors.black,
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
                for (final v in sura.verses)
                  InkWell(
                    key: _keys.putIfAbsent(v.number, GlobalKey.new),
                    onTap: () async {
                      if (!await ensureTesterName(context)) return;
                      await reviewProgress.setPosition(
                        riwaya,
                        sura.number,
                        v.number,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.positionSaved(v.number))),
                        );
                    },
                    child: Container(
                      color:
                          position?.sura == sura.number &&
                              position?.verse == v.number
                          ? const Color(0x33C9A227)
                          : null,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '${v.text}${v.endMarker}',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: style,
                      ),
                    ),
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
