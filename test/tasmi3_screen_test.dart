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

  testWidgets('révision : passages qui ne se suivent pas', (t) async {
    late QuranText text;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('tasmi3d.db'),
      );
      text = await QuranRepository().load(Riwaya.hafs);
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    // Al-Mulk 1-2, puis 20-21.
    final a = text.indexOf(67, 1), b = text.indexOf(67, 20);
    List<String> words(int i) => text.allVerses[i].text.split(' ');
    final one = [...words(a), ...words(a + 1)];
    final two = [...words(b), ...words(b + 1)];
    final speech = _FakeSpeech(t);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Tasmi3Screen(
          riwaya: Riwaya.hafs,
          text: text,
          indexes: [a, a + 1, b, b + 1],
        ),
      ),
    );
    await t.pump();
    // Le titre dit le passage en cours, le trait où reprendre ensuite.
    expect(find.textContaining('versets 1–2\n1 / 2'), findsOneWidget);
    expect(find.textContaining('versets 20–21'), findsOneWidget);
    await t.tap(find.byIcon(Icons.mic));
    await t.pump(const Duration(milliseconds: 500));
    // Les deux derniers mots d'une phrase en cours ne sont pas jugés.
    await speech.hear([...one, 'كتاب', 'قلم']);
    expect(find.textContaining('versets 20–21\n2 / 2'), findsOneWidget);
    // Des mots dits avant de reprendre ne sont pas une faute.
    await speech.hear([...one, 'كتاب', 'قلم', ...two.sublist(0, 5)]);
    expect(find.textContaining('Mot à reprendre'), findsNothing);
    // Le 6e mot du second passage manque.
    await speech.hear([
      ...one,
      'كتاب',
      'قلم',
      ...two.sublist(0, 5),
      ...two.sublist(6, 9),
    ]);
    expect(find.textContaining('Mot à reprendre'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await speech.hear(two.sublist(7), end: true);
    await t.pump(const Duration(seconds: 3));
    final n = one.length + two.length;
    expect(find.text('${n - 1} mots justes sur $n'), findsOneWidget);
    // Une récitation gardée par passage, sans les versets entre les deux.
    final kept = hifzStore.lastRecitations(Riwaya.hafs);
    expect(
      [for (final x in kept) (x.first, x.next, x.last, x.words)],
      [(a, a + 2, a + 1, one.length), (b, b + 2, b + 1, two.length)],
    );
    expect(kept.first.wrong, isEmpty);
    expect(kept.last.wrong, {5});
    expect(hifzStore.errors(Riwaya.hafs).single.index, b);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  testWidgets('« Terminer » après 6 versets d\'Al-Baqara : 6 ajoutés', (
    t,
  ) async {
    late QuranText text;
    late int first;
    const r = Riwaya.warsh;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      await openLocalStores(
        await newDatabaseFactoryMemory().openDatabase('tasmi3d.db'),
      );
      text = await QuranRepository().load(r);
      first = text.indexOf(2, 1);
      // Déjà su avant, plus loin dans la sourate, avec une erreur à revoir.
      await hifzStore.addKnown(r, text, [first + 1, first + 100]);
      await hifzStore.addError(r, first + 100);
    });
    final box = hifzStore.cards(r)[first + 100]!.box;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final sura = text.suras[1].verses;
    final words = [for (final v in sura.take(6)) ...v.text.split(' ')];
    final speech = _FakeSpeech(t);
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    double? score;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Tasmi3Screen(
          riwaya: r,
          text: text,
          indexes: [for (var i = 0; i < sura.length; i++) first + i],
          onLiveScore: (s) => score = s,
        ),
      ),
    );
    await t.pump();
    await t.tap(find.byIcon(Icons.mic));
    await t.pump(const Duration(milliseconds: 500));
    await speech.hear(words, end: true);
    await settle();
    await t.ensureVisible(find.text('Terminer'));
    await t.tap(find.text('Terminer'));
    await settle();

    final six = {for (var i = 0; i < 6; i++) first + i};
    expect(hifzStore.cards(r).keys.toSet(), {...six, first + 100});
    expect(find.text('5 versets ajoutés à ta révision'), findsOneWidget);
    final n = words.length;
    expect(find.text('$n mots justes sur $n'), findsOneWidget);
    // La suite est proposée au verset 7, et l'ancienne erreur reste.
    final x = hifzStore.lastRecitations(r).single;
    expect((x.next, x.finished), (first + 6, false));
    expect(hifzStore.hasError(r, first + 100), isTrue);

    // « Retirer » garde ce qui était su avant.
    await t.tap(find.text('Retirer'));
    await settle();
    expect(hifzStore.cards(r).keys.toSet(), {first + 1, first + 100});
    await t.tap(find.text('Remettre'));
    await settle();
    expect(hifzStore.cards(r).keys.toSet(), {...six, first + 100});

    // La note ne touche que les versets récités.
    await t.tap(find.text('Bien su'));
    await settle();
    expect(hifzStore.cards(r)[first]!.box, 2);
    expect(hifzStore.cards(r)[first + 100]!.box, box);
    expect(hifzStore.day(hifzStore.today)!.reviewed, 6);
    expect(hifzStore.tasmi3Words.values.single, (n, 0));
    // Un cercle demande le passage entier.
    expect(score, lessThan(0.05));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  // Le message de faute ne doit pas déplacer le texte, ni quand il paraît,
  // ni quand le bon mot s'affiche. Au début, puis page déjà défilée.
  for (final (locale, count) in [('fr', 10), ('ar', 10), ('fr', 160)]) {
    testWidgets('une faute ne fait pas sauter le texte ($locale, $count)', (
      t,
    ) async {
      late QuranText text;
      const r = Riwaya.warsh;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        appSettings = await AppSettings.open();
        await openLocalStores(
          await newDatabaseFactoryMemory().openDatabase('saut$locale$count.db'),
        );
        text = await QuranRepository().load(r);
      });
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      final first = text.indexOf(2, 1);
      final sura = text.suras[1].verses;
      final words = [for (final v in sura.take(20)) ...v.text.split(' ')];
      final speech = _FakeSpeech(t);
      await t.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Tasmi3Screen(
            riwaya: r,
            text: text,
            indexes: [for (var i = 0; i < sura.length; i++) first + i],
          ),
        ),
      );
      await t.pump();
      await t.tap(find.byIcon(Icons.mic));
      await t.pump(const Duration(milliseconds: 500));
      // Les deux derniers mots d'une phrase en cours ne sont pas jugés.
      await speech.hear(words.sublist(0, count + 2));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));

      final basmala = find.text(text.suras[1].headers[1]);
      double top() => t.getTopLeft(basmala).dy;
      final before = top();
      if (count > 100) expect(before, lessThan(0)); // page défilée
      // La consigne est peut-être plus haut que l'écran, ou plus construite.
      final status = find.descendant(
        of: find.byType(ListView, skipOffstage: false),
        matching: find.byType(IndexedStack, skipOffstage: false),
        skipOffstage: false,
      );
      void expectFault(bool shown) {
        if (count > 100 && status.evaluate().isEmpty) return;
        expect(t.widget<IndexedStack>(status).index, shown ? 1 : 0);
      }

      expectFault(false);

      // Un mot manque.
      await speech.hear([
        ...words.sublist(0, count),
        ...words.sublist(count + 1, count + 6),
      ]);
      expectFault(true);
      expect(top(), before);
      await t.pump(const Duration(seconds: 1));
      expect(top(), before);
      // Le bon mot s'affiche après l'attente.
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 100));
        expect(top(), before);
      }
      expectFault(false);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }
}
