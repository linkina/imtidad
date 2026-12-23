import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/audio/tasmi3_screen.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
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
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );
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
    // L'écriture dans la base prend plusieurs tours.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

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
    // Gardée dès la fin, sans attendre la note.
    final done = hifzStore.lastRecitations(Riwaya.hafs).single;
    expect((done.first, done.finished), (first, true));
    expect(done.wrong, isEmpty);
    // Les versets récités entrent en révision ; « Retirer » les en sort.
    expect(hifzStore.memorizedCount(Riwaya.hafs), sura.length);
    await t.pump();
    expect(find.text('Bien su'), findsOneWidget);
    expect(find.text('3 versets ajoutés à ta révision'), findsOneWidget);
    await t.tap(find.text('Retirer'));
    await settle();
    expect(hifzStore.memorizedCount(Riwaya.hafs), 0);
    expect(find.text('Fermer'), findsOneWidget);
    await t.tap(find.text('Remettre'));
    await settle();
    expect(hifzStore.memorizedCount(Riwaya.hafs), sura.length);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  testWidgets('tasmi3 quitté en route : passage et erreurs gardés', (t) async {
    late QuranText text;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('tasmi3b.db'),
      );
      text = await QuranRepository().load(Riwaya.hafs);
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final sura = text.suras[102].verses;
    final first = text.allVerses.indexOf(sura.first);
    final words = [for (final v in sura) ...v.text.split(' ')];
    final v1 = sura[0].text.split(' ').length;
    final v2 = sura[1].text.split(' ').length;
    final speech = _FakeSpeech(t);
    Future<void> open(bool remember) async {
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Tasmi3Screen(
            key: UniqueKey(),
            riwaya: Riwaya.hafs,
            text: text,
            indexes: [for (var i = 0; i < sura.length; i++) first + i],
            remember: remember,
          ),
        ),
      );
      await t.pump();
      await t.tap(find.byIcon(Icons.mic));
      await t.pump(const Duration(milliseconds: 500));
      // Un mot du verset 2 manque ; arrêt au début du verset 3 (les deux
      // derniers mots d'une phrase en cours ne sont pas encore jugés).
      await speech.hear([
        ...words.sublist(0, v1 + 1),
        ...words.sublist(v1 + 2, v1 + v2 + 3),
      ]);
      expect(find.textContaining('Mot à reprendre'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }

    await open(false);
    expect(hifzStore.lastRecitations(Riwaya.hafs), isEmpty);
    expect(hifzStore.hasError(Riwaya.hafs, first + 1), isTrue);
    await open(true);
    final x = hifzStore.lastRecitations(Riwaya.hafs).single;
    expect((x.first, x.next, x.finished), (first, first + 2, false));
    expect(x.wrong, {v1 + 1});
    expect(hifzStore.errors(Riwaya.hafs).single.index, first + 1);
    expect(hifzStore.continuation(Riwaya.hafs, text)!.first, first + 2);
    // Seuls les versets récités en entier entrent en révision.
    expect(hifzStore.cards(Riwaya.hafs).keys, [first, first + 1]);
  });

  testWidgets('tasmi3 quitté en route : ajout annoncé, annulable', (t) async {
    late QuranText text;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('tasmi3c.db'),
      );
      text = await QuranRepository().load(Riwaya.hafs);
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final first = text.indexOf(103, 1);
    final sura = text.suras[102].verses;
    final words = [for (final v in sura) ...v.text.split(' ')];
    final n = sura[0].text.split(' ').length + sura[1].text.split(' ').length;
    final speech = _FakeSpeech(t);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('accueil')),
      ),
    );
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => Tasmi3Screen(
          riwaya: Riwaya.hafs,
          text: text,
          indexes: [first, first + 1, first + 2],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.mic));
    await t.pump(const Duration(milliseconds: 500));
    await speech.hear(words.sublist(0, n + 3));
    nav.pop();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(t.takeException(), isNull);
    expect(hifzStore.memorizedCount(Riwaya.hafs), 2);
    expect(find.text('2 versets ajoutés à ta révision'), findsOneWidget);
    await t.tap(find.text('Retirer'));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(hifzStore.memorizedCount(Riwaya.hafs), 0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });
}
