import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/account/account_service.dart';
import 'package:imtidad/src/app/share.dart';
import 'package:imtidad/src/firebase/firebase_config.dart';
import 'package:imtidad/src/widget/home_widget_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('iPhone : pas de lien Google Play, refusé par Apple', () {
    expect(appShareUrl, isNot(contains('play.google.com')));
    expect(appStoreUrl ?? '', isNot(contains('play.google.com')));
  });

  test('iPhone : jamais la configuration Firebase d\'Android', () {
    expect(currentFirebaseOptions?.appId ?? '', isNot(contains(':android:')));
  });

  test('iPhone : Google n\'est jamais proposé sans Apple', () {
    if (account.available) expect(account.appleAvailable, isTrue);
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
}
