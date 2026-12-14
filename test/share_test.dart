import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/adhkar/dhikr_share.dart';
import 'package:imtidad/src/app/share.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/groups_screen.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = AdhkarData.parse(
    File('assets/adhkar/morning_evening.json').readAsStringSync(),
  );
  const channel = MethodChannel('imtidad/device');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (c) async {
          calls.add(c);
          return true;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test('un dhikr se partage avec sa source et la mention de l\'app', () {
    final d = data.items.firstWhere((d) => d.quran == null);
    final text = loadQuran(hafsDocx);
    final ar = dhikrShareText(
      d,
      text: text,
      riwaya: Riwaya.hafs,
      lang: 'ar',
      footer: 'F',
    );
    expect(ar, startsWith(d.ar));
    expect(ar, contains(d.sourceAr));
    expect(ar, endsWith('F'));
    final fr = dhikrShareText(
      d,
      text: text,
      riwaya: Riwaya.hafs,
      lang: 'fr',
      footer: 'F',
    );
    expect(fr, contains(d.sourceEn));
    final linked = dhikrShareText(
      d,
      text: text,
      riwaya: Riwaya.hafs,
      lang: 'ar',
      footer: 'F',
      link: 'https://exemple.test',
    );
    expect(linked, endsWith('F\nhttps://exemple.test'));
  });

  test('un passage du Coran se partage avec le texte officiel', () {
    final d = data.items.firstWhere((d) => d.quran != null);
    final text = loadQuran(hafsDocx);
    final shared = dhikrShareText(
      d,
      text: text,
      riwaya: Riwaya.hafs,
      lang: 'ar',
      footer: 'F',
    );
    for (final p in d.quran!.paragraphs(text, Riwaya.hafs)) {
      expect(shared, contains(p));
    }
  });

  test('le partage passe d\'abord par WhatsApp', () async {
    expect(await shareText('salam'), isTrue);
    expect(calls.single.method, 'share');
    expect(calls.single.arguments['text'], 'salam');
    expect(calls.single.arguments['packages'], contains('com.whatsapp'));
  });

  testWidgets('l\'invitation d\'un cercle s\'envoie par WhatsApp', (t) async {
    const g = Group(
      id: 'g',
      name: 'Famille',
      code: 'ABC123',
      ownerUid: 'u',
      split: KhatmaSplit.hizb,
      riwaya: 'hafs',
      round: 1,
      memberUids: ['u'],
    );
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showInvite(context, g),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Envoyer par WhatsApp'));
    await t.pump();
    expect(calls.single.arguments['text'], contains('ABC123'));
  });
}
