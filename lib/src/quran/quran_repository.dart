import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'kfgqpc_document.dart';

/// Les deux riwayas proposées, avec leur fichier officiel et leur police.
enum Riwaya {
  hafs('assets/quran/hafs/kfgqpc-hafs-3.0.docx', 'KFGQPC Hafs', 6236),
  warsh('assets/quran/warsh/kfgqpc-warsh-3.0.docx', 'KFGQPC Warsh', 6214);

  const Riwaya(this.asset, this.fontFamily, this.expectedVerses);

  final String asset;
  final String fontFamily;
  final int expectedVerses;
}

/// Charge le texte officiel d'une riwaya (une seule fois par lancement).
///
/// Étape 1 : lecture directe du document officiel. Une base locale prendra
/// le relais à l'étape 3 pour accélérer l'ouverture.
class QuranRepository {
  QuranRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final _loaded = <Riwaya, Future<QuranText>>{};

  /// Un échec n'est pas gardé en mémoire : la prochaine ouverture réessaie.
  Future<QuranText> load(Riwaya riwaya) => _loaded.putIfAbsent(
    riwaya,
    () => _load(riwaya).catchError((Object e, StackTrace st) {
      _loaded.remove(riwaya);
      debugPrint('Texte officiel ${riwaya.name} illisible : $e\n$st');
      Error.throwWithStackTrace(e, st);
    }),
  );

  Future<QuranText> _load(Riwaya riwaya) async {
    final data = await _bundle.load(riwaya.asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final text = await compute(KfgqpcDocument.parse, bytes);
    if (text.verseCount != riwaya.expectedVerses || text.suras.length != 114) {
      throw KfgqpcFormatException(
        'contenu inattendu pour ${riwaya.name} : ${text.verseCount} versets',
      );
    }
    return text;
  }
}

final quranRepository = QuranRepository();
