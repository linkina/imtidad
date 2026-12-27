import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/usage_stats.dart';
import 'package:imtidad/src/firebase/firebase_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('imtidad/usage');
  final calls = <String>[];
  late UsageStats stats;

  Future<void> start([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    calls.clear();
    stats = UsageStats(channel: channel, supported: true);
    await stats.load();
  }

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add('${call.method} ${(call.arguments as Map).values.single}');
          return null;
        });
  });

  test("rien n'est envoyé sans réponse, ni après un non", () async {
    await start();
    stats.show('a', UsageScreen.home);
    expect(calls, isEmpty);
    await stats.setConsent(false);
    stats.show('b', UsageScreen.hifz);
    expect(calls, ['enable false']);
    // Au lancement suivant non plus.
    await start({'usage.consent': false});
    stats.show('a', UsageScreen.home);
    expect(calls, isEmpty);
  });

  test("après un oui : l'écran ouvert, puis chaque changement", () async {
    await start();
    stats.show('a', UsageScreen.home);
    await stats.setConsent(true);
    stats.show('b', UsageScreen.wird);
    stats.show('c', UsageScreen.wird); // Même nom : pas de doublon.
    stats.hide('c');
    stats.show('d', UsageScreen.tafsir);
    stats.hide('d');
    stats.hide('b');
    await pumpEventQueue();
    expect(calls, [
      'enable true',
      'screen Accueil',
      'screen Wird',
      'screen Tafsir',
      'screen Wird',
      'screen Accueil',
    ]);
    await stats.setConsent(false);
    stats.show('e', UsageScreen.hifz);
    expect(calls.last, 'enable false');
  });

  test('un oui est gardé au lancement suivant', () async {
    await start({'usage.consent': true});
    expect(stats.consent, isTrue);
    expect(calls, ['enable true']);
  });

  test('la question : jamais le premier jour, ni après une réponse', () async {
    await start();
    final day1 = DateTime(2026, 12, 28, 9);
    final day2 = DateTime(2026, 12, 29, 9);
    expect(await stats.shouldAsk(now: day1), isFalse);
    expect(await stats.shouldAsk(now: day1), isFalse);
    expect(await stats.shouldAsk(now: day2), isTrue);
    await stats.setConsent(false);
    expect(await stats.shouldAsk(now: day2), isFalse);
  });

  test('iPhone et web : aucune question, aucun envoi', () async {
    SharedPreferences.setMockInitialValues({'usage.consent': true});
    calls.clear();
    final off = UsageStats(channel: channel, supported: false);
    await off.load();
    off.show('a', UsageScreen.home);
    await off.setConsent(true);
    expect(await off.shouldAsk(now: DateTime(2027)), isFalse);
    expect(calls, isEmpty);
  });

  test('le manifeste coupe la mesure et la publicité', () {
    final xml = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), ' ');
    for (final name in [
      'firebase_analytics_collection_enabled',
      'google_analytics_adid_collection_enabled',
      'google_analytics_default_allow_ad_storage',
      'google_analytics_default_allow_ad_user_data',
      'google_analytics_default_allow_ad_personalization_signals',
    ]) {
      expect(xml, contains('android:name="$name" android:value="false"'));
    }
    expect(xml, contains('permission.AD_ID" tools:node="remove"'));
  });

  test('valeurs Firebase Android : les mêmes que dans le code Dart', () {
    final xml = File('android/app/src/main/res/values/firebase.xml')
        .readAsStringSync();
    const o = imtidadFirebaseOptions;
    for (final (name, value) in [
      ('google_app_id', o.appId),
      ('google_api_key', o.apiKey),
      ('gcm_defaultSenderId', o.messagingSenderId),
      ('project_id', o.projectId),
      ('google_storage_bucket', o.storageBucket!),
    ]) {
      expect(xml, contains('name="$name" translatable="false">$value<'));
    }
  });

  for (final lang in ['ar', 'fr', 'en']) {
    testWidgets('pop-up ($lang) : oui et non de même taille', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      bool? answer;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await showDialog<bool>(
                context: context,
                builder: (_) => const UsageConsentDialog(),
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final buttons = find.byType(FilledButton);
      expect(buttons, findsNWidgets(2));
      expect(tester.getSize(buttons.at(0)), tester.getSize(buttons.at(1)));
      await tester.tap(buttons.at(1));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });
  }
}
