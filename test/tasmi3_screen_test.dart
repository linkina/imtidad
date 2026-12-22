import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/audio/tasmi3_screen.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/storage/local_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Une fausse reconnaissance vocale : le test dit ce qu'elle entend.
class _FakeSpeech {
  static const _channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
  final WidgetTester t;
  int listens = 0;

  _FakeSpeech(this.t) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      switch (call.method) {
        case 'initialize' || 'has_permission':
          return true;
        case 'locales':
          return ['ar-SA:Arabe'];
        case 'listen':
          listens++;
          _send('notifyStatus', 'listening');
          return true;
        case 'stop':
          _send('notifyStatus', 'notListening');
          _send('notifyStatus', 'done');
          return true;
      }
      return null;
    });
  }

  void _send(String method, String arg) {
    t.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall(method, arg)),
      (_) {},
    );
  }

  Future<void> hear(List<String> words, {bool end = false}) async {
    _send(
      'textRecognition',
      jsonEncode({
        'alternates': [
          {'recognizedWords': words.join(' '), 'confidence': 0.9},
        ],
        'resultType': end ? 2 : 0,
      }),
    );
    await t.pump();
  }
}

void main() {
  testWidgets('une faute redite pendant l\'attente est acceptée', (t) async {
    late QuranText text;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('tasmi3.db'),
      );
      text = await QuranRepository().load(Riwaya.hafs);
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    // Al-Asr (103), texte officiel de l'app.
    final sura = text.suras[102].verses;
    final first = text.allVerses.indexOf(sura.first);
    final words = [for (final v in sura) ...v.text.split(' ')];
    final speech = _FakeSpeech(t);
    double? score;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Tasmi3Screen(
          riwaya: Riwaya.hafs,
          text: text,
          indexes: [for (var i = 0; i < sura.length; i++) first + i],
          onLiveScore: (s) => score = s,
        ),
      ),
    );
    await t.pump();
    await t.tap(find.byIcon(Icons.mic));
    await t.pump(const Duration(milliseconds: 500));
    expect(speech.listens, 1);

    // Le 3e mot manque.
    await speech.hear([words[0], words[1], words[3], words[4], words[5]]);
    expect(find.textContaining('Mot à reprendre'), findsOneWidget);

    // Le micro se rouvre tout seul, bien avant les 15 secondes.
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 2));
    expect(speech.listens, 2);

    // Le mot redit suffit : on reprend aussitôt.
    await speech.hear([words[2]]);
    expect(find.textContaining('Mot à reprendre'), findsNothing);

    await speech.hear(words.sublist(2), end: true);
    await t.pump(const Duration(seconds: 3));
    final n = words.length;
    expect(find.text('$n mots justes sur $n'), findsOneWidget);
    expect(score, isNull); // seulement à la fermeture

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });
}
