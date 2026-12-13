import 'package:just_audio_background/just_audio_background.dart'
    show MediaItem;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';

import '../audio/recitation_player.dart';

/// Son d'une notification de prière.
enum PrayerSound { adhan, bip, system, silent }

/// Adhans proposés (fichiers d'AlAdhan, dans android/app/src/main/res/raw).
/// Pour la source, voir tool/adhan_import/.
const adhanVoices = <(String, String)>[
  ('adhan_alafasy', 'Mishary Rashid Alafasy'),
  ('adhan_alafasy_2', 'Mishary Rashid Alafasy (2)'),
  ('adhan_alafasy_dubai', 'Mishary Rashid Alafasy (Dubaï)'),
  ('adhan_zahrani', 'Mansour Al-Zahrani'),
  ('adhan_nafees', 'Ahmad al-Nafees'),
  ('adhan_ozcan', 'Hafiz Mustafa Özcan'),
];

/// Adhans du Fajr (avec « as-salātu khayrun mina n-nawm »).
const fajrVoices = <(String, String)>[
  ('fajr_zahrani', 'Mansour Al-Zahrani'),
  ('fajr_adhan', 'AlAdhan'),
];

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

String voiceName(String raw) => [
  ...adhanVoices,
  ...fajrVoices,
].firstWhere((v) => v.$1 == raw, orElse: () => (raw, raw)).$2;

/// Détails Android d'une notification avec ce son. Le son d'un canal ne
/// peut plus changer une fois créé : un canal par son.
AndroidNotificationDetails soundDetails({
  required String channel,
  required String channelName,
  required String? raw,
  required bool silent,
}) {
  final key = silent ? 'silent' : (raw ?? 'system');
  return AndroidNotificationDetails(
    '${channel}_$key',
    '$channelName · ${raw == null ? (silent ? '—' : 'Android') : voiceNameOr(raw)}',
    importance: silent ? Importance.low : Importance.high,
    priority: silent ? Priority.low : Priority.high,
    playSound: !silent,
    sound: raw == null ? null : RawResourceAndroidNotificationSound(raw),
  );
}

String voiceNameOr(String raw) => switch (raw) {
  'rappel_cloche' => 'Cloche',
  'rappel_goutte' => 'Goutte',
  'rappel_bip' => 'Bip',
  _ => voiceName(raw),
};

/// Écoute d'un son (aperçu dans les réglages), par le lecteur unique.
abstract final class SoundPreview {
  static String? playing;

  static Future<void> play(String raw) async {
    final player = RecitationPlayer.instance.sharedPlayer;
    await RecitationPlayer.instance.stop();
    playing = raw;
    await player.setAudioSource(
      AudioSource.uri(
        Uri.parse('android.resource://com.imtidad.app/raw/$raw'),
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
