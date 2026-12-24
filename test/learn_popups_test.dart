import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/audio/recitation_player.dart';
import 'package:imtidad/src/hifz/learn_screen.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/similar_verses_view.dart';
import 'package:imtidad/src/tafsir/tafsir_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

/// Écoute simulée : retient les pauses et les reprises.
class _FakePlayer extends RecitationPlayer {
  _FakePlayer({this.active = true, this.playing = true}) : super.forTest();

  @override
  bool active;
  @override
  bool playing;
  final calls = <String>[];

  @override
  Future<void> pause() async {
    calls.add('pause');
    playing = false;
    notifyListeners();
  }

  @override
  void resume() {
    calls.add('resume');
    playing = true;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    active = playing = false;
  }

  void startLate() {
    active = playing = true;
    notifyListeners();
  }
}

void main() {
  final hafs = loadQuran(hafsDocx);
  final withSimilar = hafs.indexOf(2, 49);

  Future<void> open(WidgetTester t, _FakePlayer player, int index) async {
    SharedPreferences.setMockInitialValues({});
    appSettings = await AppSettings.open();
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LearnScreen(
          riwaya: Riwaya.hafs,
          text: hafs,
          indexes: [index],
          player: player,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> closeSheet(WidgetTester t) async {
    await t.tapAt(const Offset(10, 10));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  final tafsir = find.widgetWithText(OutlinedButton, 'Tafsir');
  final similar = find.byIcon(Icons.compare_arrows);

  testWidgets('tafsir : pause à l’ouverture, reprise à la fermeture', (
    t,
  ) async {
    final player = _FakePlayer();
    await open(t, player, withSimilar);
    await tap(t, tafsir);
    expect(find.byType(TafsirView), findsOneWidget);
    expect(player.calls, ['pause']);
    await closeSheet(t);
    expect(find.byType(TafsirView), findsNothing);
    expect(player.calls, ['pause', 'resume']);
  });

  testWidgets('passages similaires : même pause, sans quitter la séance', (
    t,
  ) async {
    final player = _FakePlayer();
    await open(t, player, withSimilar);
    await tap(t, similar);
    expect(find.byType(SimilarVersesList), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsNothing);
    expect(player.calls, ['pause']);
    await closeSheet(t);
    expect(player.calls, ['pause', 'resume']);
  });

  testWidgets('une écoute déjà en pause, ou absente, ne démarre pas', (
    t,
  ) async {
    for (final player in [
      _FakePlayer(playing: false),
      _FakePlayer(active: false, playing: false),
    ]) {
      await t.pumpWidget(const SizedBox());
      await open(t, player, withSimilar);
      await tap(t, tafsir);
      await closeSheet(t);
      expect(player.calls, isEmpty);
    }
  });

  testWidgets('une écoute qui démarre pendant la fenêtre attend', (t) async {
    final player = _FakePlayer(active: false, playing: false);
    await open(t, player, withSimilar);
    await tap(t, tafsir);
    player.startLate();
    await t.pump();
    expect(player.calls, ['pause']);
    await closeSheet(t);
    expect(player.calls, ['pause', 'resume']);
  });

  testWidgets('verset masqué : le tafsir ne le montre pas tout seul', (
    t,
  ) async {
    await open(t, _FakePlayer(), withSimilar);
    final v = hafs.allVerses[withSimilar];
    final verse = find.descendant(
      of: find.byType(TafsirView),
      matching: find.text('${v.text}${v.endMarker}'),
    );
    await tap(t, tafsir);
    expect(verse, findsOneWidget);
    await closeSheet(t);

    await tap(t, find.text('Tout masquer'));
    await tap(t, tafsir);
    expect(verse, findsNothing);
    await tap(t, find.text('Afficher le verset'));
    expect(verse, findsOneWidget);
  });

  testWidgets('sans passage similaire : seulement le tafsir', (t) async {
    await open(t, _FakePlayer(), 0);
    expect(tafsir, findsOneWidget);
    expect(similar, findsNothing);
  });
}
