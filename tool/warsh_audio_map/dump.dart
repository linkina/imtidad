// Écrit les versets d'un document officiel (docx) en JSON, pour map.py.
// Usage : dart run tool/warsh_audio_map/dump.dart <docx> <sortie.json>
import 'dart:convert';
import 'dart:io';

import 'package:imtidad/src/quran/kfgqpc_document.dart';

void main(List<String> args) {
  final text = KfgqpcDocument.parse(File(args[0]).readAsBytesSync());
  File(args[1]).writeAsStringSync(
    jsonEncode([
      for (final s in text.suras) [for (final v in s.verses) v.text],
    ]),
  );
}
