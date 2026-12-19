import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/app_update.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('imtidad/update-test');
  final calls = <String>[];
  var answer = 'available';

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return switch (call.method) {
            'check' => answer,
            'start' => true,
            _ => null,
          };
        });
  });

  Future<void> fromAndroid(String state) => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('state', state)),
        (_) {},
      );

  test('nouvelle version : proposée, téléchargée, puis redémarrage', () async {
    final u = AppUpdate(channel: channel, android: true);
    answer = 'available';
    await u.check();
    expect(u.state, AppUpdateState.available);
    // Pas de redémarrage tant que rien n'est téléchargé.
    await u.complete();
    expect(calls, isNot(contains('complete')));
    await u.start();
    expect(u.state, AppUpdateState.downloading);
    await fromAndroid('downloaded');
    expect(u.state, AppUpdateState.downloaded);
    await u.complete();
    expect(calls, contains('complete'));
  });

  test('échec du téléchargement : on revient à rien', () async {
    final u = AppUpdate(channel: channel, android: true);
    await u.check();
    await fromAndroid('failed');
    expect(u.state, AppUpdateState.none);
  });

  test('hors du Play Store : erreur ignorée, rien à proposer', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => throw PlatformException(code: 'update'),
        );
    final u = AppUpdate(channel: channel, android: true);
    await u.check();
    expect(u.state, AppUpdateState.none);
  });

  test('ailleurs qu\'Android : aucun appel', () async {
    final u = AppUpdate(channel: channel, android: false);
    await u.check();
    await u.start();
    expect(calls, isEmpty);
    expect(u.state, AppUpdateState.none);
  });
}
