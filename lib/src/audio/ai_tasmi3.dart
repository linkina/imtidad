import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:recite_quran/recite_quran.dart';

import '../quran/kfgqpc_document.dart';

/// Un fichier du tasmi3 IA, téléchargé seulement si l'utilisateur le
/// demande (rien n'est dans l'app tant qu'il ne l'active pas).
class AiFile {
  const AiFile({
    required this.name,
    required this.url,
    required this.size,
    required this.sha256,
  });

  /// Nom du fichier dans le dossier de support de l'app.
  final String name;
  final String url;
  final int size;
  final String sha256;
}

/// Modèle et données du tasmi3 IA (Hafs seulement, hors ligne).
///
/// Le modèle Zipformer vient de la release publiée par l'auteur de
/// recite_quran ; les données phonétiques (compressées) sont dans ce dépôt,
/// tool/tasmi3_model/. Les empreintes SHA-256 garantissent que le fichier
/// reçu est exactement celui qui a été vérifié.
class AiTasmi3Model extends ChangeNotifier {
  AiTasmi3Model._();

  static final instance = AiTasmi3Model._();

  /// Le moteur natif n'existe que sur Android (pas de web, iOS plus tard).
  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Nom attendu par SherpaEngine (préfixe v2_zipformer_).
  static const modelFile = AiFile(
    name: 'v2_zipformer_zipformer_p_arabic_v3.int8.onnx',
    url:
        'https://github.com/Iam-Muslim/Natlu/releases/download/models-latest/'
        'zipformer_p_arabic_v3.int8.onnx',
    size: 72705392,
    sha256: '6a5ddafa9c5e5c01260d30264031b341785bdc152e9ef1d569b41c8c278508eb',
  );

  static const phonemesFile = AiFile(
    name: 'tasmi3_ia_phonemes.json.gz',
    url:
        'https://raw.githubusercontent.com/linkina/imtidad/40286ac5a979c7389275eb06102e0511f8b0eaf3/'
        'tool/tasmi3_model/ordered_quran_phonemes.json.gz',
    size: 1877635,
    sha256: 'cac764421adfb88bca7ea33594093f13398e49c1a4ec17bc21889c423c018ab7',
  );

  static const files = [phonemesFile, modelFile];

  /// Taille totale à télécharger, en octets.
  static int get totalBytes => files.fold(0, (n, f) => n + f.size);

  bool downloading = false;
  double progress = 0;
  bool? _installed;

  Future<File> _file(AiFile f) async =>
      File('${(await getApplicationSupportDirectory()).path}/${f.name}');

  /// Tous les fichiers sont là, à la bonne taille.
  Future<bool> installed() async {
    if (!supported) return false;
    if (_installed != null) return _installed!;
    for (final f in files) {
      final file = await _file(f);
      if (!await file.exists() || await file.length() != f.size) {
        return _installed = false;
      }
    }
    return _installed = true;
  }

  /// Le résultat de [installed] déjà connu (null avant la 1re vérification).
  bool? get isInstalled => _installed;

  /// Télécharge les fichiers qui manquent, avec vérification SHA-256.
  Future<void> download() async {
    if (!supported || downloading) return;
    downloading = true;
    progress = 0;
    notifyListeners();
    final client = HttpClient();
    try {
      var done = 0;
      for (final f in files) {
        final file = await _file(f);
        if (await file.exists() && await file.length() == f.size) {
          done += f.size;
          continue;
        }
        await file.parent.create(recursive: true);
        final req = await client.getUrl(Uri.parse(f.url));
        final res = await req.close();
        if (res.statusCode != 200) {
          throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(f.url));
        }
        final tmp = File('${file.path}.part');
        final sink = tmp.openWrite();
        final digest = _DigestSink();
        final hasher = sha256.startChunkedConversion(digest);
        var got = 0;
        var lastNotify = 0;
        await for (final chunk in res) {
          sink.add(chunk);
          hasher.add(chunk);
          got += chunk.length;
          if (got - lastNotify > 512 * 1024) {
            lastNotify = got;
            progress = (done + got) / totalBytes;
            notifyListeners();
          }
        }
        await sink.close();
        hasher.close();
        if (got != f.size || digest.value.toString() != f.sha256) {
          await tmp.delete();
          throw const FormatException('Fichier du tasmi3 IA invalide');
        }
        await tmp.rename(file.path);
        done += f.size;
        progress = done / totalBytes;
        notifyListeners();
      }
      _installed = true;
    } finally {
      client.close();
      downloading = false;
      notifyListeners();
    }
  }

  /// Supprime le modèle et les données (l'ancien mode reste disponible).
  Future<void> delete() async {
    if (!supported) return;
    for (final f in files) {
      final file = await _file(f);
      if (await file.exists()) await file.delete();
      final tmp = File('${file.path}.part');
      if (await tmp.exists()) await tmp.delete();
    }
    _installed = false;
    notifyListeners();
  }

  /// Données phonétiques décompressées (lecture hors du fil principal).
  Future<String> readPhonemes() async {
    final path = (await _file(phonemesFile)).path;
    return compute(_readGzip, path);
  }
}

String _readGzip(String path) =>
    utf8.decode(gzip.decode(File(path).readAsBytesSync()));

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// Correspondance entre les mots du moteur (numérotés dans toute la
/// sourate) et les mots de notre passage (texte officiel découpé aux
/// espaces). Le moteur ne sert qu'à suivre la récitation : seul notre
/// texte est affiché.
class AiWordMap {
  AiWordMap._(
    this.sura,
    this.startWord,
    this._starts,
    this._counts,
    this._offsets,
  );

  final int sura;

  /// Premier mot du passage, dans la numérotation du moteur.
  final int startWord;

  final List<int> _starts;
  final List<int> _counts;
  final List<int> _offsets;

  /// Construit la correspondance, ou null si le passage n'est pas dans une
  /// seule sourate ou si un verset n'a pas le même nombre de mots des deux
  /// côtés (15:7 par exemple) : l'app garde alors l'ancien mode.
  ///
  /// [engineStart] et [engineCount] donnent, pour chaque verset du passage,
  /// son premier mot et son nombre de mots chez le moteur.
  static AiWordMap? build({
    required List<Verse> verses,
    required int Function(int ayah) engineStart,
    required int Function(int ayah) engineCount,
  }) {
    if (verses.isEmpty) return null;
    final sura = verses.first.sura;
    final starts = <int>[], counts = <int>[], offsets = <int>[];
    var offset = 0;
    for (final v in verses) {
      if (v.sura != sura) return null;
      final ours = v.text.split(' ').length;
      if (engineCount(v.number) != ours) return null;
      starts.add(engineStart(v.number));
      counts.add(ours);
      offsets.add(offset);
      offset += ours;
    }
    return AiWordMap._(sura, starts.first, starts, counts, offsets);
  }

  /// Mot du moteur pour un mot du passage.
  int toEngine(int passageWord) {
    for (var i = _offsets.length - 1; i >= 0; i--) {
      if (passageWord >= _offsets[i]) {
        return _starts[i] + passageWord - _offsets[i];
      }
    }
    return startWord;
  }

  /// Mot du passage pour un mot du moteur (null s'il est hors du passage).
  int? toPassage(int engineWord) {
    for (var i = 0; i < _starts.length; i++) {
      final d = engineWord - _starts[i];
      if (d >= 0 && d < _counts[i]) return _offsets[i] + d;
    }
    return null;
  }
}

/// Une séance de tasmi3 IA : micro → moteur → mots reconnus ou sautés.
class AiTasmi3Session {
  AiTasmi3Session._(this._recite);

  final ReciteQuran _recite;
  final _audio = AudioProcessor();
  AiWordMap? _map;
  StreamSubscription<WordMatchedEvent>? _sub;

  /// Prépare le moteur (une à quelques secondes : modèle de 73 Mo).
  static Future<AiTasmi3Session> open() async {
    final model = AiTasmi3Model.instance;
    final recite = ReciteQuran(
      repository: QuranRepository(
        QuranMetadataService(loader: model.readPhonemes),
      ),
      config: TrackerConfig.normal(),
      isTajweed: false,
    );
    await recite.initialize();
    return AiTasmi3Session._(recite);
  }

  /// Fixe le passage ; null si la correspondance avec notre texte échoue.
  Future<AiWordMap?> setPassage(List<Verse> verses) async {
    final repo = _recite.repository;
    await repo.loadSurahAsync(verses.first.sura);
    final sura = verses.first.sura;
    final map = AiWordMap.build(
      verses: verses,
      engineStart: (a) => repo.getAyahStartGlobalIndex(sura, a),
      engineCount: (a) => repo.getVerse(sura, a)?.phonemeWords.length ?? -1,
    );
    _map = map;
    if (map != null) restart();
    return map;
  }

  /// Repart du début du passage.
  void restart() {
    final map = _map;
    if (map == null) return;
    _recite.resetBuffer();
    _recite.setTargetSurah(map.sura, startGlobalWord: map.startWord);
  }

  /// Reprend le suivi au mot [passageWord] du passage (après une faute).
  void resumeAt(int passageWord) {
    final map = _map;
    if (map == null) return;
    _recite.resetBuffer();
    _recite.jumpToWord(map.toEngine(passageWord));
  }

  /// Écoute le micro. [onWord] reçoit le mot du passage et s'il a été
  /// sauté (true) ou reconnu (false).
  Future<void> start(void Function(int word, bool missed) onWord) async {
    final map = _map;
    if (map == null) return;
    await _sub?.cancel();
    _sub = _recite.onWordMatched.listen((e) {
      if (e.isNeutral) return;
      final k = map.toPassage(e.wordId);
      if (k != null) onWord(k, e.isRed);
    });
    await _audio.start(
      onChunk: (Float32List chunk, bool isFinal) =>
          _recite.feedAudioChunk(chunk, isFinal: isFinal),
    );
  }

  Future<void> pause() async {
    await _audio.stop();
  }

  Future<void> dispose() async {
    await _audio.stop();
    await _sub?.cancel();
    _recite.dispose();
  }
}
