import 'dart:io';

import 'package:just_audio_background/just_audio_background.dart'
    show MediaItem;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';

import '../audio/recitation_player.dart';
import '../prayer/prayer_notifications.dart';

/// Son d'une notification de prière.
/// [adhanShort] : l'adhan s'arrête après le premier « Allāhu akbar, Allāhu
/// akbar » (fichiers `<voix>_court` dans res/raw).
enum PrayerSound { adhan, adhanShort, bip, system, silent }

/// Suffixe des adhans courts.
const shortSuffix = '_court';

/// Vrai pour un fichier d'adhan (complet ou court) : il est joué par l'app,
/// ce qui permet de le couper avec les boutons du téléphone.
bool isAdhanFile(String? raw) =>
    raw != null && (raw.startsWith('adhan_') || raw.startsWith('fajr_'));

/// Adhans proposés (fichiers d'AlAdhan, dans android/app/src/main/res/raw).
/// Pour la source, voir tool/adhan_import/.
const adhanVoices = <(String, String)>[
  ('adhan_alafasy_dubai', 'Mishary Rashid Alafasy'),
  ('adhan_zahrani', 'Mansour Al-Zahrani'),
];

/// Adhans du Fajr (avec « as-salātu khayrun mina n-nawm »).
const fajrVoices = <(String, String)>[('fajr_zahrani', 'Mansour Al-Zahrani')];

/// Son des autres rappels : sons créés pour Imtidad.
enum ReminderSound {
  cloche('rappel_cloche'),
  goutte('rappel_goutte'),
  bip('rappel_bip'),
  system(null),
  silent(null);

  const ReminderSound(this.raw);

  /// Fichier dans res/raw, ou null (son du téléphone / aucun).
  final String? raw;
}

String voiceName(String raw) {
  final short = raw.endsWith(shortSuffix);
  final base = short ? raw.substring(0, raw.length - shortSuffix.length) : raw;
  final name = [
    ...adhanVoices,
    ...fajrVoices,
  ].firstWhere((v) => v.$1 == base, orElse: () => (base, base)).$2;
  return short ? '$name (court)' : name;
}

/// Détails Android d'une notification avec ce son. Le son d'un canal ne
/// peut plus changer une fois créé : un canal par son.
AndroidNotificationDetails soundDetails({
  required String channel,
  required String channelName,
  required String? raw,
  required bool silent,
  String? stopLabel,
}) {
  final key = silent ? 'silent' : (raw ?? 'system');
  return AndroidNotificationDetails(
    '${channel}_$key',
    '$channelName · ${raw == null ? (silent ? '—' : 'Android') : voiceNameOr(raw)}',
    importance: silent ? Importance.low : Importance.high,
    priority: silent ? Priority.low : Priority.high,
    playSound: !silent,
    sound: raw == null ? null : RawResourceAndroidNotificationSound(raw),
    // Visible en entier sur l'écran verrouillé, avec un bouton qui coupe
    // le son sans déverrouiller : effacer la notification arrête son son.
    visibility: stopLabel == null ? null : NotificationVisibility.public,
    actions: stopLabel == null || silent
        ? null
        : [
            AndroidNotificationAction(
              stopAction,
              stopLabel,
              cancelNotification: true,
              showsUserInterface: false,
            ),
          ],
  );
}

/// Bouton « Arrêter » des notifications de prière.
const stopAction = 'stop';

String voiceNameOr(String raw) => switch (raw) {
  'rappel_cloche' => 'Cloche',
  'rappel_goutte' => 'Goutte',
  'rappel_bip' => 'Bip',
  _ => voiceName(raw),
};

/// Adresse d'un son livré avec l'app : res/raw sur Android, à côté de
/// l'exécutable (Runner.app) sur iPhone.
Uri soundUri(String raw) => PrayerNotifications.isIphone
    ? File('${File(Platform.resolvedExecutable).parent.path}/$raw.caf').uri
    : Uri.parse('android.resource://com.imtidad.app/raw/$raw');

/// Écoute d'un son (aperçu dans les réglages), par le lecteur unique.
abstract final class SoundPreview {
  static String? playing;

  static Future<void> play(String raw) async {
    final player = RecitationPlayer.instance.sharedPlayer;
    await RecitationPlayer.instance.stop();
    playing = raw;
    await player.setAudioSource(
      AudioSource.uri(
        soundUri(raw),
        tag: MediaItem(id: 'sound:$raw', title: voiceNameOr(raw)),
      ),
    );
    // play() se termine à la fin du son (ou à l'arrêt).
    await player.play();
    if (playing == raw) playing = null;
  }

  static Future<void> stop() async {
    playing = null;
    await RecitationPlayer.instance.sharedPlayer.stop();
  }
}
