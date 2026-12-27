import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/account/account_service.dart';
import 'package:imtidad/src/app/share.dart';
import 'package:imtidad/src/firebase/firebase_config.dart';
import 'package:imtidad/src/prayer/iphone_alarms.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/sounds.dart';
import 'package:imtidad/src/widget/home_widget_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('iPhone : pas de lien Google Play, refusé par Apple', () {
    expect(appShareUrl, isNot(contains('play.google.com')));
    expect(appStoreUrl ?? '', isNot(contains('play.google.com')));
  });

  test('iPhone : jamais la configuration Firebase d\'Android', () {
    expect(currentFirebaseOptions.appId, contains(':ios:'));
    // Retour de la connexion Google : même identifiant, à l'envers.
    final id = currentFirebaseOptions.iosClientId!;
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      contains(id.split('.').reversed.join('.')),
    );
  });

  test('iPhone : Google n\'est jamais proposé sans Apple', () {
    expect(account.available, isTrue);
    expect(account.appleAvailable, isTrue);
  });

  test('iPhone : pas de widgets pour l\'instant', () {
    expect(HomeWidgetSync.supported, isFalse);
    expect(HomeWidgetSync.hidden, isTrue);
  });

  test('iPhone : le partage passe par le menu du système', () async {
    const channel = MethodChannel('imtidad/device');
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(await shareText('texte'), isTrue);
    expect(calls, ['share']);
  });

  test('iPhone : adhan court à la place de l\'adhan complet', () async {
    SharedPreferences.setMockInitialValues({'prayer.sound.isha': 'bip'});
    final s = await PrayerSettings.open();
    expect(s.sound(PrayerName.dhuhr), PrayerSound.adhanShort);
    expect(s.soundFile(PrayerName.fajr), endsWith(shortSuffix));
    expect(s.sound(PrayerName.isha), PrayerSound.bip);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(s.sound(PrayerName.dhuhr), PrayerSound.adhan);
  });

  test('iPhone : chaque son proposé est livré avec l\'app', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    for (final raw in [
      for (final v in [...adhanVoices, ...fajrVoices]) '${v.$1}$shortSuffix',
      for (final r in ReminderSound.values) ?r.raw,
    ]) {
      expect(File('ios/Runner/Sounds/$raw.caf').existsSync(), isTrue);
      expect(project, contains('$raw.caf in Resources'));
      expect(iphoneSound(raw).sound, '$raw.caf');
    }
    expect(iphoneSound('').sound, isNull);
    expect(iphoneSound('rappel_bip', silent: true).presentSound, isFalse);
  });

  test('iPhone : les 60 prochaines notifications, sans les passées', () {
    final now = DateTime(2026, 12, 26);
    Map<String, Object> at(int h) => {
      'id': h,
      'at': now.add(Duration(hours: h)).millisecondsSinceEpoch,
    };
    final next = nearestEntries([for (var h = 100; h >= -5; h--) at(h)], now);
    expect(next.length, IphoneAlarms.maxPending);
    expect(next.first['id'], 1);
    expect(next.last['id'], 60);
  });
}
