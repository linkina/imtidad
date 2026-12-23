import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../quran/kfgqpc_document.dart';
import 'mp3_silence.dart';
import 'recitation.dart';
import 'sura_timings.dart';

/// Récitations téléchargées à la demande, sourate par sourate, dans le
/// stockage privé de l'app (jamais partagées ni réutilisées ailleurs).
class AudioDownloads extends ChangeNotifier {
  AudioDownloads._();

  static final instance = AudioDownloads._();

  static bool get supported => !kIsWeb;

  Directory? _root;

  @visibleForTesting
  set rootForTest(Directory d) => _root = d;

  /// Sourate en cours de téléchargement et avancement (0 à 1).
  String? downloading;
  double progress = 0;

  Future<Directory> _dir() async => _root ??= Directory(
    '${(await getApplicationSupportDirectory()).path}/audio',
  );

  String _name(int sura, int verse) =>
      '${sura.toString().padLeft(3, '0')}${verse.toString().padLeft(3, '0')}'
      '.mp3';

  /// Fichier audio [verse] : numéro de fichier de la récitation (compte
  /// Hafs pour les récitations Warsh d'EveryAyah, voir [audioFilesFor]).
  Future<File> fileFor(Reciter r, int sura, int verse) async =>
      File('${(await _dir()).path}/${r.id}/${_name(sura, verse)}');

  /// Silence de [d] entre deux versets, créé une fois. Le silence intégré
  /// au lecteur ne passait pas sur certains téléphones.
  ///
  /// Avec [like] (un fichier de la récitation), le silence est un MP3 au
  /// même format : un silence WAV 16 kHz mono obligeait Android à refaire
  /// sa sortie audio à chaque pause, et le début du verset suivant se
  /// perdait parfois. Le WAV ne sert que si ce format n'est pas reconnu.
  Future<File> silenceFile(Duration d, {File? like}) async {
    final format = like == null ? null : await _formatOf(like);
    if (format != null) {
      final f = File(
        '${(await _dir()).path}/silence_${d.inMilliseconds}_${format.key}.mp3',
      );
      if (!await f.exists()) {
        await f.parent.create(recursive: true);
        await f.writeAsBytes(silentMp3(format, d.inMilliseconds), flush: true);
      }
      return f;
    }
    final f = File('${(await _dir()).path}/silence_${d.inMilliseconds}.wav');
    if (!await f.exists()) {
      await f.parent.create(recursive: true);
      await f.writeAsBytes(silenceWav(d.inMilliseconds), flush: true);
    }
    return f;
  }

  /// Format MP3 lu au début de [f] (tag ID3 compris), ou null.
  Future<Mp3Format?> _formatOf(File f) async {
    try {
      final raf = await f.open();
      try {
        final head = await raf.read(256 * 1024);
        return Mp3Format.read(head);
      } finally {
        await raf.close();
      }
    } catch (_) {
      return null;
    }
  }

  /// WAV 16 kHz mono 16 bits, rempli de zéros.
  static Uint8List silenceWav(int milliseconds) {
    const rate = 16000;
    final samples = rate * milliseconds ~/ 1000;
    final dataLen = samples * 2;
    final b = ByteData(44 + dataLen);
    void tag(int at, String t) {
      for (var i = 0; i < 4; i++) {
        b.setUint8(at + i, t.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    return b.buffer.asUint8List();
  }

  String _sss(int sura) => sura.toString().padLeft(3, '0');

  /// Sourate entière (récitations MP3Quran) et ses minutages par verset.
  Future<File> suraFile(Reciter r, int sura) async =>
      File('${(await _dir()).path}/${r.id}/${_sss(sura)}.mp3');

  Future<File> timingFile(Reciter r, int sura) async =>
      File('${(await _dir()).path}/${r.id}/${_sss(sura)}.json');

  /// Minutages enregistrés avec la sourate, ou null.
  Future<List<VerseTiming>?> localTimings(Reciter r, int sura) async {
    if (!supported) return null;
    final f = await timingFile(r, sura);
    if (!await f.exists()) return null;
    return SuraTimings.decode(await f.readAsString());
  }

  /// Fichier local du verset s'il a été téléchargé.
  Future<File?> localFile(Reciter r, int sura, int verse) async {
    if (!supported) return null;
    final f = await fileFor(r, sura, verse);
    return await f.exists() ? f : null;
  }

  Future<bool> hasSura(Reciter r, Sura sura) async {
    if (!supported) return false;
    if (r.wholeSura) {
      return await (await suraFile(r, sura.number)).exists() &&
          await (await timingFile(r, sura.number)).exists();
    }
    for (final n in audioFilesOfSura(r, sura)) {
      if (!await (await fileFor(r, sura.number, n)).exists()) {
        return false;
      }
    }
    return true;
  }

  /// Sourates des versets [indexes] (index globaux) pas encore téléchargées.
  /// Sur le téléphone, l'écoute ne lit que des fichiers téléchargés : ces
  /// sourates doivent l'être d'abord. Sur le web : liste vide.
  Future<List<Sura>> missingSuras(
    Reciter r,
    QuranText text,
    Iterable<int> indexes,
  ) async {
    // Sur le web, rien ne se télécharge : la récitation est lue en ligne.
    if (!supported) return const [];
    final numbers = {for (final i in indexes) text.allVerses[i].sura};
    return [
      for (final n in numbers.toList()..sort())
        if (!await hasSura(r, text.suras[n - 1])) text.suras[n - 1],
    ];
  }

  /// Télécharge tous les versets de [sura] qui manquent.
  Future<void> downloadSura(Reciter r, Sura sura) =>
      _download(r, '${r.id}:${sura.number}', [sura]);

  /// Télécharge tout le Coran (les versets qui manquent), sourate par
  /// sourate. [cancelDownload] l'arrête ; ce qui est déjà là reste.
  Future<void> downloadQuran(Reciter r, QuranText text) =>
      _download(r, '${r.id}:all', text.suras);

  bool _cancel = false;

  /// Arrête le téléchargement en cours après le verset en cours.
  void cancelDownload() => _cancel = true;

  /// Téléchargement en cours : un nouveau attend qu'il soit fini (avant,
  /// il ne faisait rien, et la fenêtre de téléchargement restait muette).
  Future<void>? _running;

  /// Délai sans aucune donnée reçue avant d'abandonner un verset : un
  /// serveur qui ne répond plus bloquait le téléchargement pour toujours.
  static const stallTimeout = Duration(seconds: 30);

  Future<void> _download(Reciter r, String id, List<Sura> suras) async {
    if (!supported) return;
    while (_running != null) {
      try {
        await _running;
      } catch (_) {}
    }
    final run = _run(r, id, suras);
    _running = run;
    try {
      await run;
    } finally {
      if (identical(_running, run)) _running = null;
    }
  }

  Future<void> _run(Reciter r, String id, List<Sura> suras) async {
    downloading = id;
    progress = 0;
    _cancel = false;
    notifyListeners();
    // Unités d'avancement : un fichier par verset, ou une par sourate
    // entière (avec l'avancement en octets de la sourate en cours).
    final total = r.wholeSura
        ? suras.length
        : suras.fold<int>(0, (n, s) => n + audioFilesOfSura(r, s).length);
    // Les serveurs des récitations peuvent refuser l'identité par défaut
    // du client Dart (« Dart/x (dart:io) ») : on se présente comme un
    // navigateur, comme la vérification des adresses qui passait.
    final client = HttpClient()
      ..userAgent = userAgent
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 15);
    try {
      var done = 0;
      for (final sura in suras) {
        if (r.wholeSura) {
          if (_cancel) return;
          await _downloadWholeSura(client, r, sura, (part) {
            progress = (done + part) / total;
            notifyListeners();
          });
          if (_cancel) return;
          done++;
          progress = done / total;
          notifyListeners();
          continue;
        }
        for (final n in audioFilesOfSura(r, sura)) {
          if (_cancel) return;
          final f = await fileFor(r, sura.number, n);
          if (!await f.exists()) {
            await f.parent.create(recursive: true);
            final req = await client
                .getUrl(r.verseUrl(sura.number, n))
                .timeout(stallTimeout);
            final res = await req.close().timeout(stallTimeout);
            if (res.statusCode != 200) {
              throw HttpException('HTTP ${res.statusCode}');
            }
            final tmp = File('${f.path}.part');
            await res.timeout(stallTimeout).pipe(tmp.openWrite());
            if (!looksLikeMp3(await _head(tmp))) {
              await tmp.delete();
              throw const FormatException('fichier audio invalide');
            }
            await tmp.rename(f.path);
          }
          done++;
          progress = done / total;
          notifyListeners();
        }
      }
    } finally {
      client.close();
      downloading = null;
      _cancel = false;
      notifyListeners();
    }
  }

  /// Sourate entière + minutages. Les minutages d'abord (petits) : leur
  /// numérotation est vérifiée avant de télécharger le son.
  Future<void> _downloadWholeSura(
    HttpClient client,
    Reciter r,
    Sura sura,
    void Function(double part) onProgress,
  ) async {
    final mp3 = await suraFile(r, sura.number);
    final json = await timingFile(r, sura.number);
    if (await mp3.exists() && await json.exists()) return;
    await mp3.parent.create(recursive: true);
    final timings = r.timingAsset != null
        ? await SuraTimings.fromAsset(r, sura.number)
        : await _apiTimings(client, r, sura.number);
    final problem = SuraTimings.problem(timings, sura.verses.length);
    if (problem != null) throw FormatException(problem);
    if (!await mp3.exists()) {
      final res =
          await (await client
                  .getUrl(r.suraUrl(sura.number))
                  .timeout(stallTimeout))
              .close()
              .timeout(stallTimeout);
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final length = res.contentLength;
      final tmp = File('${mp3.path}.part');
      final sink = tmp.openWrite();
      var received = 0;
      try {
        await for (final chunk in res.timeout(stallTimeout)) {
          if (_cancel) break;
          sink.add(chunk);
          received += chunk.length;
          if (length > 0) onProgress(received / length);
        }
      } finally {
        await sink.close();
      }
      if (_cancel) {
        await tmp.delete();
        return;
      }
      if (!looksLikeMp3(await _head(tmp))) {
        await tmp.delete();
        throw const FormatException('fichier audio invalide');
      }
      await tmp.rename(mp3.path);
    }
    await json.writeAsString(SuraTimings.encode(timings), flush: true);
  }

  Future<List<VerseTiming>> _apiTimings(
    HttpClient client,
    Reciter r,
    int sura,
  ) async {
    final timingRes =
        await (await client
                .getUrl(SuraTimings.apiUrl(r.timingRead!, sura))
                .timeout(stallTimeout))
            .close()
            .timeout(stallTimeout);
    if (timingRes.statusCode != 200) {
      throw HttpException('minutages : HTTP ${timingRes.statusCode}');
    }
    return SuraTimings.parseApi(
      await timingRes.timeout(stallTimeout).transform(utf8.decoder).join(),
    );
  }

  static const userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36';

  /// Raison courte d'un échec de téléchargement, pour le message d'erreur.
  static String errorReason(Object e) => switch (e) {
    HttpException(:final message) => message,
    HandshakeException() => 'TLS',
    SocketException(:final osError, :final message) =>
      'réseau : ${osError?.message ?? message}',
    FormatException(:final message) when message.startsWith('minutages') =>
      message,
    FormatException() => 'fichier invalide',
    TimeoutException() => 'pas de réponse du serveur',
    _ => e.runtimeType.toString(),
  };

  Future<List<int>> _head(File f) async {
    final out = <int>[];
    await for (final chunk in f.openRead(0, 4096)) {
      out.addAll(chunk);
    }
    return out;
  }

  /// Début d'un fichier MP3 : balise ID3 ou trame audio, éventuellement
  /// après quelques octets nuls (les fichiers Warsh d'Al-Dosary pour
  /// Al-Baqara commencent par 417 zéros). Une page d'erreur enregistrée à
  /// la place du son est refusée.
  @visibleForTesting
  static bool looksLikeMp3(List<int> head) {
    var i = 0;
    while (i < head.length && head[i] == 0) {
      i++;
    }
    if (head.length - i < 3) return false;
    if (head[i] == 0x49 && head[i + 1] == 0x44 && head[i + 2] == 0x33) {
      return true;
    }
    return head[i] == 0xFF && (head[i + 1] & 0xE0) == 0xE0;
  }

  Future<void> deleteSura(Reciter r, Sura sura) async {
    if (r.wholeSura) {
      for (final f in [
        await suraFile(r, sura.number),
        await timingFile(r, sura.number),
      ]) {
        if (await f.exists()) await f.delete();
      }
      notifyListeners();
      return;
    }
    for (final n in audioFilesOfSura(r, sura)) {
      final f = await fileFor(r, sura.number, n);
      if (await f.exists()) await f.delete();
    }
    notifyListeners();
  }

  /// Place utilisée par tous les fichiers téléchargés, en octets.
  Future<int> usedBytes() async {
    if (!supported) return 0;
    final d = await _dir();
    if (!await d.exists()) return 0;
    var n = 0;
    await for (final e in d.list(recursive: true)) {
      if (e is File) n += await e.length();
    }
    return n;
  }

  Future<void> deleteAll() async {
    if (!supported) return;
    final d = await _dir();
    if (await d.exists()) await d.delete(recursive: true);
    notifyListeners();
  }
}
