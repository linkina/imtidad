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

  Future<void> play(
    PlaybackPlan plan,
    Reciter reciter,
    QuranText text, {
    String Function(int verseIndex)? title,
  }) async {
    await stop();
    final player = _player ??= AudioPlayer();
    final sources = <AudioSource>[];
    final items = <int?>[];
    for (final i in plan.sequence) {
      final v = text.allVerses[i];
      final local = await AudioDownloads.instance.localFile(
        reciter,
        v.sura,
        v.number,
      );
      sources.add(
        AudioSource.uri(
          local?.uri ?? reciter.verseUrl(v.sura, v.number),
          tag: MediaItem(
            id: '${reciter.id}:$i',
            title: title?.call(i) ?? '${v.sura}:${v.number}',
            artist: reciter.nameLatin,
          ),
        ),
      );
      items.add(i);
      if (plan.pause > Duration.zero) {
        sources.add(
          SilenceAudioSource(
            duration: plan.pause,
            tag: MediaItem(
              id: '${reciter.id}:$i:pause',
              title: title?.call(i) ?? '${v.sura}:${v.number}',
              artist: reciter.nameLatin,
            ),
          ),
        );
        items.add(null);
      }
    }
    _plan = plan;
    _items = items;
    _subs.add(player.currentIndexStream.listen(_onIndex));
    _subs.add(player.playerStateStream.listen(_onState));
    await player.setAudioSources(sources);
    await player.setSpeed(plan.speed);
    notifyListeners();
    unawaited(player.play());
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
