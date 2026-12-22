import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:recite_quran/recite_quran.dart';

import '../quran/kfgqpc_document.dart';
import '../quran/text_tools.dart';
import 'tasmi3.dart';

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
  AiWordMap._(this.sura, this._engine)
    : _back = {for (var k = 0; k < _engine.length; k++) ?_engine[k]: k};

  final int sura;

  /// Mot du moteur de chaque mot du passage (null : pas d'équivalent).
  final List<int?> _engine;
  final Map<int, int> _back;

  /// Premier mot du passage, dans la numérotation du moteur.
  int get startWord => _engine.firstWhere((e) => e != null)!;

  /// Dernier mot du passage, dans la numérotation du moteur.
  int get endWord => _engine.lastWhere((e) => e != null)!;

  /// Mots du passage qui ont un équivalent chez le moteur.
  int get mapped => _back.length;

  /// Nombre de mots du passage.
  int get length => _engine.length;

  /// Dernier mot du passage qui a un équivalent chez le moteur.
  int get lastMapped => _engine.lastIndexWhere((e) => e != null);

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
    final engine = <int?>[];
    for (final v in verses) {
      if (v.sura != sura) return null;
      final ours = v.text.split(' ').length;
      if (engineCount(v.number) != ours) return null;
      final first = engineStart(v.number);
      for (var i = 0; i < ours; i++) {
        engine.add(first + i);
      }
    }
    return AiWordMap._(sura, engine);
  }

  /// Warsh (essai) : le moteur ne connaît que le Hafs. On aligne les mots
  /// de la sourate en Warsh sur ceux de la même sourate en Hafs (lettres de
  /// base, mêmes mots à quelques exceptions près), puis chaque mot Hafs sur
  /// le moteur. [warshSura] et [hafsSura] sont les versets de toute la
  /// sourate ; [passage] est une suite de versets de [warshSura].
  /// Null si le passage n'est pas dans une seule sourate, ou si trop peu de
  /// mots trouvent leur équivalent.
  static AiWordMap? across({
    required List<Verse> passage,
    required List<Verse> warshSura,
    required List<Verse> hafsSura,
    required int Function(int ayah) engineStart,
    required int Function(int ayah) engineCount,
  }) {
    if (passage.isEmpty) return null;
    final sura = passage.first.sura;
    if (passage.any((v) => v.sura != sura)) return null;
    // Mots Hafs de la sourate, et leur mot chez le moteur.
    final hafsWords = <String>[];
    final hafsEngine = <int?>[];
    for (final v in hafsSura) {
      final words = v.text.split(' ');
      final ok = engineCount(v.number) == words.length;
      final first = ok ? engineStart(v.number) : 0;
      for (var i = 0; i < words.length; i++) {
        hafsWords.add(words[i]);
        hafsEngine.add(ok ? first + i : null);
      }
    }
    // Mots Warsh de la sourate, et place du passage.
    final warshWords = <String>[];
    var from = -1;
    for (final v in warshSura) {
      if (v.number == passage.first.number) from = warshWords.length;
      warshWords.addAll(v.text.split(' '));
    }
    if (from < 0) return null;
    final count = [for (final v in passage) ...v.text.split(' ')].length;
    if (from + count > warshWords.length) return null;
    final align = alignWords(warshWords, hafsWords);
    final engine = <int?>[
      for (var k = from; k < from + count; k++)
        if (align[k] case final h?) hafsEngine[h] else null,
    ];
    final map = AiWordMap._(sura, engine);
    final keys = engine.length;
    if (map.mapped == 0 || map.mapped < keys * 0.8) return null;
    return map;
  }

  /// Mot du moteur pour un mot du passage (le plus proche qui a un
  /// équivalent).
  int toEngine(int passageWord) {
    for (var k = passageWord; k < _engine.length; k++) {
      if (_engine[k] case final e?) return e;
    }
    for (var k = passageWord - 1; k >= 0; k--) {
      if (_engine[k] case final e?) return e;
    }
    return startWord;
  }

  /// Mot du passage pour un mot du moteur (null s'il est hors du passage).
  int? toPassage(int engineWord) => _back[engineWord];
}

/// Un passage sur une ou plusieurs sourates : le moteur ne suit qu'une
/// sourate à la fois, on garde donc une correspondance par sourate, avec
/// la place de son premier mot dans le passage.
class AiPassagePlan {
  AiPassagePlan._(this.parts, this.offsets);

  final List<AiWordMap> parts;
  final List<int> offsets;

  /// Découpe [verses] par sourate et construit chaque correspondance avec
  /// [mapOf]. Null si l'une d'elles échoue (on garde alors le téléphone).
  static AiPassagePlan? build(
    List<Verse> verses,
    AiWordMap? Function(List<Verse> suraVerses) mapOf,
  ) {
    if (verses.isEmpty) return null;
    final parts = <AiWordMap>[];
    final offsets = <int>[];
    var offset = 0;
    var i = 0;
    while (i < verses.length) {
      var j = i;
      while (j < verses.length && verses[j].sura == verses[i].sura) {
        j++;
      }
      final map = mapOf(verses.sublist(i, j));
      if (map == null) return null;
      parts.add(map);
      offsets.add(offset);
      offset += map.length;
      i = j;
    }
    return AiPassagePlan._(parts, offsets);
  }

  /// Partie (sourate) qui contient le mot [passageWord] du passage.
  int partOf(int passageWord) {
    for (var p = parts.length - 1; p > 0; p--) {
      if (passageWord >= offsets[p]) return p;
    }
    return 0;
  }

  /// Mot du passage pour un mot du moteur dans la partie [part].
  int? toPassage(int part, int engineWord) {
    final k = parts[part].toPassage(engineWord);
    return k == null ? null : k + offsets[part];
  }

  /// Mot du moteur (dans sa partie) pour un mot du passage.
  int toEngine(int passageWord) {
    final p = partOf(passageWord);
    return parts[p].toEngine(passageWord - offsets[p]);
  }

  /// Dernier mot suivi de la partie [part], dans le passage.
  int lastOf(int part) => offsets[part] + parts[part].lastMapped;
}

/// Aligne deux textes presque identiques (Warsh et Hafs d'une sourate) :
/// pour chaque mot de [a], son mot dans [b] (null s'il n'en a pas). On
/// avance ensemble, et sur une différence on cherche à se recaler un peu
/// plus loin sur deux mots qui se suivent ; sinon les deux mots sont
/// pris comme le même mot écrit autrement.
List<int?> alignWords(List<String> a, List<String> b) {
  final ka = [for (final w in a) searchKey(w)];
  final kb = [for (final w in b) searchKey(w)];
  bool same(int i, int j) =>
      i < ka.length && j < kb.length && sameWord(kb[j], ka[i]);
  bool sync(int i, int j) =>
      same(i, j) &&
      (i + 1 >= ka.length || j + 1 >= kb.length || same(i + 1, j + 1));
  final out = List<int?>.filled(a.length, null);
  var i = 0, j = 0;
  while (i < ka.length && j < kb.length) {
    if (same(i, j)) {
      out[i++] = j++;
      continue;
    }
    // Un seul mot différent, la suite est la même.
    if (sync(i + 1, j + 1)) {
      out[i++] = j++;
      continue;
    }
    var moved = false;
    for (var d = 1; d <= 6 && !moved; d++) {
      for (var x = 0; x <= d; x++) {
        if (sync(i + x, j + d - x)) {
          i += x;
          j += d - x;
          moved = true;
          break;
        }
      }
    }
    if (!moved) out[i++] = j++;
  }
  return out;
}

/// Une séance de tasmi3 IA : micro → moteur → mots reconnus ou sautés.
class AiTasmi3Session {
  AiTasmi3Session._(this._recite);

  final ReciteQuran _recite;
  final _audio = AudioProcessor();
  AiPassagePlan? _plan;
  StreamSubscription<WordMatchedEvent>? _sub;

  /// Sourate suivie en ce moment (indice dans le plan).
  int _part = 0;

  /// Juste après un passage à la sourate suivante, le moteur peut encore
  /// envoyer un mot de l'ancienne : on n'accepte alors que les premiers
  /// mots de la nouvelle.
  bool _justSwitched = false;
  static const _switchWindow = 6;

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

  /// Fixe le passage, sur une ou plusieurs sourates ; false si la
  /// correspondance avec notre texte échoue. En Warsh, [warshSura] et
  /// [hafsSura] donnent toute une sourate dans les deux lectures : le
  /// moteur suit le texte Hafs.
  Future<bool> setPassage(
    List<Verse> verses, {
    List<Verse> Function(int sura)? warshSura,
    List<Verse> Function(int sura)? hafsSura,
  }) async {
    final repo = _recite.repository;
    for (final sura in {for (final v in verses) v.sura}) {
      await repo.loadSurahAsync(sura);
    }
    final plan = AiPassagePlan.build(verses, (part) {
      final sura = part.first.sura;
      int start(int a) => repo.getAyahStartGlobalIndex(sura, a);
      int count(int a) => repo.getVerse(sura, a)?.phonemeWords.length ?? -1;
      return warshSura != null && hafsSura != null
          ? AiWordMap.across(
              passage: part,
              warshSura: warshSura(sura),
              hafsSura: hafsSura(sura),
              engineStart: start,
              engineCount: count,
            )
          : AiWordMap.build(
              verses: part,
              engineStart: start,
              engineCount: count,
            );
    });
    _plan = plan;
    // Le modèle entend parfois un mot Warsh assez loin de sa forme Hafs : on
    // laisse un peu plus de marge avant de le dire faux.
    if (warshSura != null) {
      _recite.updateConfig(
        TrackerConfig.normal().copyWith(omissionDoubtCost: 0.45),
      );
    }
    if (plan != null) restart();
    return plan != null;
  }

  /// Le moteur suit la sourate [part], à partir de son mot [engineWord].
  void _follow(int part, int engineWord) {
    final plan = _plan!;
    _justSwitched = part != _part;
    _part = part;
    _recite.resetBuffer();
    _recite.setTargetSurah(
      plan.parts[part].sura,
      startGlobalWord: engineWord,
      endGlobalWord: plan.parts[part].endWord,
    );
  }

  /// Repart du début du passage.
  void restart() {
    final plan = _plan;
    if (plan == null) return;
    _part = 0;
    _justSwitched = false;
    _follow(0, plan.parts.first.startWord);
  }

  /// Reprend le suivi au mot [passageWord] du passage (un indice qui fait
  /// passer à la sourate suivante).
  void resumeAt(int passageWord) {
    final plan = _plan;
    if (plan == null) return;
    final part = plan.partOf(passageWord);
    if (part != _part) {
      _follow(part, plan.toEngine(passageWord));
      _justSwitched = false;
      return;
    }
    _recite.resetBuffer();
    _recite.jumpToWord(plan.toEngine(passageWord));
  }

  /// Comme [resumeAt], mais seulement si le mot est dans une autre
  /// sourate que celle suivie (indice « mot suivant »).
  void keepUpWith(int passageWord) {
    final plan = _plan;
    if (plan == null || plan.partOf(passageWord) == _part) return;
    resumeAt(passageWord);
  }

  /// Écoute le micro. [onWord] reçoit le mot du passage et s'il a été
  /// sauté (true) ou reconnu (false). À la fin d'une sourate, le moteur
  /// passe tout seul à la suivante.
  Future<void> start(void Function(int word, bool missed) onWord) async {
    final plan = _plan;
    if (plan == null) return;
    await _sub?.cancel();
    _sub = _recite.onWordMatched.listen((e) {
      if (e.isNeutral) return;
      final part = _part;
      final k = plan.toPassage(part, e.wordId);
      if (k == null) return;
      if (_justSwitched) {
        if (k - plan.offsets[part] >= _switchWindow) return;
        _justSwitched = false;
      }
      onWord(k, e.isRed);
      if (k >= plan.lastOf(part) && part < plan.parts.length - 1) {
        _follow(part + 1, plan.parts[part + 1].startWord);
      }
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
