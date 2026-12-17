import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../quran/kfgqpc_document.dart';
import 'audio_downloads.dart';
import 'recitation.dart';

/// Lecteur des récitations : suit le verset en cours pour le surligner.
class RecitationPlayer extends ChangeNotifier {
  RecitationPlayer._();

  static final instance = RecitationPlayer._();

  AudioPlayer? _player;
  final _subs = <StreamSubscription<Object?>>[];

  PlaybackPlan? _plan;
  List<int?> _items = const [];

  /// Verset (index global) en cours de lecture, ou null.
  int? get currentVerse => _current;
  int? _current;

  bool get playing => _player?.playing ?? false;

  /// Le lecteur unique de l'app. just_audio_background n'accepte qu'un
  /// lecteur : un second (pour réécouter son enregistrement) ne joue rien.
  AudioPlayer get sharedPlayer => _player ??= AudioPlayer();
  bool get active => _plan != null;
  PlaybackPlan? get plan => _plan;

  /// Répétition en cours du verset (1 à verseRepeat).
  int get repetition => _repetition;
  int _repetition = 1;

  /// Initialise la lecture en arrière-plan (au lancement de l'app).
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.imtidad.app.audio',
        androidNotificationChannelName: 'Récitation',
        androidNotificationOngoing: true,
      );
    } catch (_) {
      // Sans notification, l'écoute marche quand même app ouverte.
    }
  }

  /// Appelé quand un fichier téléchargé ne se lit pas (l'écoute s'arrête).
  VoidCallback? onFailure;

  /// Raison courte du dernier échec, montrée avec le message.
  String? lastError;

  static String errorReason(Object e) => switch (e) {
    PlayerException(:final code, :final message) =>
      message == null ? 'code $code' : 'code $code : $message',
    _ => e.runtimeType.toString(),
  };

  /// Lance l'écoute. Sur le téléphone, seuls les fichiers téléchargés sont
  /// lus : renvoie false sans rien jouer s'il en manque un. Sur le web
  /// (pas de stockage), les versets sont lus en ligne.
  Future<bool> play(
    PlaybackPlan plan,
    Reciter reciter,
    QuranText text, {
    String Function(int verseIndex)? title,
  }) async {
    await stop();
    final sources = <AudioSource>[];
    final items = <int?>[];
    // Le web n'a pas de fichiers : silence en données intégrées.
    final silence = plan.pause <= Duration.zero
        ? null
        : kIsWeb
        ? Uri.dataFromBytes(
            AudioDownloads.silenceWav(plan.pause.inMilliseconds),
            mimeType: 'audio/wav',
          )
        : (await AudioDownloads.instance.silenceFile(plan.pause)).uri;
    // Chaque élément a son identifiant (un verset répété revient
    // plusieurs fois dans la liste).
    var n = 0;
    for (final i in plan.sequence) {
      final v = text.allVerses[i];
      // Sur le web, rien n'est téléchargé : lecture en ligne.
      final Uri uri;
      if (kIsWeb) {
        uri = reciter.verseUrl(v.sura, v.number);
      } else {
        final local = await AudioDownloads.instance.localFile(
          reciter,
          v.sura,
          v.number,
        );
        if (local == null) return false;
        uri = local.uri;
      }
      sources.add(
        AudioSource.uri(
          uri,
          tag: MediaItem(
            id: '${reciter.id}:$i:${n++}',
            title: title?.call(i) ?? '${v.sura}:${v.number}',
            artist: reciter.nameLatin,
          ),
        ),
      );
      items.add(i);
      if (silence != null) {
        sources.add(
          AudioSource.uri(
            silence,
            tag: MediaItem(
              id: '${reciter.id}:$i:${n++}:pause',
              title: title?.call(i) ?? '${v.sura}:${v.number}',
              artist: reciter.nameLatin,
            ),
          ),
        );
        items.add(null);
      }
    }
    final player = _player ??= AudioPlayer();
    _plan = plan;
    _items = items;
    _subs.add(player.currentIndexStream.listen(_onIndex));
    _subs.add(player.playbackEventStream.listen((_) {}, onError: _fail));
    _subs.add(player.playerStateStream.listen(_onState));
    try {
      await player.setAudioSources(sources);
      await player.setSpeed(plan.speed);
    } catch (e) {
      await _fail(e);
      return true;
    }
    notifyListeners();
    unawaited(player.play().catchError(_fail));
    return true;
  }

  /// Un fichier ne se lit pas : arrêter (sinon le bouton reste sur pause,
  /// sans son) et prévenir l'écran.
  Future<void> _fail(Object e) async {
    if (_plan == null) return;
    lastError = errorReason(e);
    await stop();
    onFailure?.call();
  }

  void _onIndex(int? index) {
    if (index == null || index >= _items.length) return;
    final verse = _items[index];
    if (verse == null) return;
    // Numéro de la répétition : versets identiques juste avant.
    var rep = 1;
    for (var j = index - 1; j >= 0; j--) {
      final x = _items[j];
      if (x == null) continue;
      if (x != verse) break;
      rep++;
    }
    final perVerse = _plan?.verseRepeat ?? 1;
    _repetition = ((rep - 1) % perVerse) + 1;
    _current = verse;
    notifyListeners();
  }

  void _onState(PlayerState s) {
    if (s.processingState == ProcessingState.completed) {
      unawaited(stop());
    } else {
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    final p = _player;
    if (p == null) return;
    p.playing ? await p.pause() : await p.play();
    notifyListeners();
  }

  Future<void> setSpeed(double speed) async {
    final plan = _plan;
    if (plan == null) return;
    _plan = plan.copyWith(speed: speed);
    await _player?.setSpeed(speed);
    notifyListeners();
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _player?.stop();
    _plan = null;
    _items = const [];
    _current = null;
    _repetition = 1;
    notifyListeners();
  }
}
