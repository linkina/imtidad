import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:imtidad/src/quran/kfgqpc_document.dart';

/// Les tests lisent les fichiers directement depuis le dépôt.
Uint8List readBytes(String path) => File(path).readAsBytesSync();

dynamic readJson(String path) => jsonDecode(File(path).readAsStringSync());

final _cache = <String, QuranText>{};

const hafsDocx = 'assets/quran/hafs/kfgqpc-hafs-3.0.docx';
const warshDocx = 'assets/quran/warsh/kfgqpc-warsh-3.0.docx';

QuranText loadQuran(String path) =>
    _cache.putIfAbsent(path, () => KfgqpcDocument.parse(readBytes(path)));
