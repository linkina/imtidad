import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/sounds.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('l\'adhan court a un fichier pour chaque voix', () {
    for (final (raw, _) in [...adhanVoices, ...fajrVoices]) {
      final f = File('android/app/src/main/res/raw/$raw$shortSuffix.ogg');
      expect(f.existsSync(), isTrue, reason: f.path);
    }
  });

  test('adhan court : fichier _court, joué par l\'app', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await PrayerSettings.open();
    await s.setSound(PrayerName.fajr, PrayerSound.adhanShort);
    await s.setSound(PrayerName.dhuhr, PrayerSound.adhanShort);
    expect(s.soundFile(PrayerName.fajr), '${s.fajrVoice}$shortSuffix');
    expect(s.soundFile(PrayerName.dhuhr), '${s.adhanVoice}$shortSuffix');
    expect(isAdhanFile(s.soundFile(PrayerName.dhuhr)), isTrue);
    expect(isAdhanFile(s.soundFile(PrayerName.asr)), isTrue);
    expect(isAdhanFile(ReminderSound.bip.raw), isFalse);
    expect(voiceName('adhan_zahrani_court'), 'Mansour Al-Zahrani (court)');
  });
}
