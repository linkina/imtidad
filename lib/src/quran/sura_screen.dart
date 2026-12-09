import 'package:material_ui/material_ui.dart';

import 'kfgqpc_document.dart';
import 'quran_repository.dart';

/// Affichage d'une sourate pour la vérification visuelle du texte et des
/// signes. Chaque chaîne affichée vient telle quelle du document officiel.
class SuraScreen extends StatelessWidget {
  const SuraScreen({super.key, required this.riwaya, required this.sura});

  final Riwaya riwaya;
  final Sura sura;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: riwaya.fontFamily,
      fontSize: 26,
      height: 2,
      color: Colors.black,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          sura.headers.first,
          textDirection: TextDirection.rtl,
          style: TextStyle(fontFamily: riwaya.fontFamily, fontSize: 24),
        ),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final header in sura.headers.skip(1))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(header, textAlign: TextAlign.center, style: style),
              ),
            Text.rich(
              TextSpan(
                children: [
                  for (final v in sura.verses) ...[
                    TextSpan(text: v.text),
                    TextSpan(text: '${v.endMarker} '),
                  ],
                ],
              ),
              textAlign: TextAlign.justify,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}
