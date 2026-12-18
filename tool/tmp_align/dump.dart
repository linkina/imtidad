import 'dart:convert';
import 'dart:io';
import 'package:imtidad/src/quran/kfgqpc_document.dart';

void main(List<String> a) {
  final t = KfgqpcDocument.parse(File(a[0]).readAsBytesSync());
  final out = [
    for (final s in t.suras)
      {'h': s.headers, 'v': [for (final v in s.verses) v.text]},
  ];
  File(a[1]).writeAsStringSync(jsonEncode(out));
}
