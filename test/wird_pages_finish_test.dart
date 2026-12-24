import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/bookmarks.dart';
import 'package:imtidad/src/reader/mushaf_reader_screen.dart';
import 'package:imtidad/src/tafsir/tafsir_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/test_support.dart';

void main() {
  final hafs = loadQuran(hafsDocx);

  Future<void> open(WidgetTester t, ReaderMode mode, {int start = 0}) async {
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      appSettings = await AppSettings.open();
      final db = await newDatabaseFactoryMemory().openDatabase('p.db');
      wirdStore = await WirdStore.open(db);
      bookmarkStore = await BookmarkStore.open(db);
      likedStore = await BookmarkStore.open(db, name: 'liked');
      await wirdStore.setPosition(Riwaya.hafs, start);
      final text = await quranRepository.load(Riwaya.hafs);
      await QuranDivisions.load(Riwaya.hafs, text);
      await loadNuzulQuietly();
    });
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MushafReaderScreen(riwaya: Riwaya.hafs, mode: mode),
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('ouvrir'));
    await t.pump();
    for (var i = 0; i < 100 && find.byType(PageView).evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(PageView), findsOneWidget);
  }

  /// Laisse la base en mémoire écrire, puis l'écran se redessiner.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  /// Ferme l'écran : le temps de lecture est enregistré à la fermeture.
  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await settle(t);
  }

  testWidgets('« J’ai fini » compte aussi la dernière page', (t) async {
    await open(t, ReaderMode.wird);
    expect(find.text('La page 1 sera comptée'), findsOneWidget);

    // Page suivante : à gauche, donc glisser vers la droite.
    await t.fling(find.byType(PageView), const Offset(500, 0), 1500);
    await settle(t);
    final page1 = hafs.versesOnPage(1).length;
    final page2 = hafs.versesOnPage(2).length;
    expect(wirdStore.today.verses, page1);
    expect(find.text('La page 2 sera comptée'), findsOneWidget);

    await t.tap(find.text("J'ai fini"));
    await settle(t);
    expect(find.text('Lecture enregistrée'), findsOneWidget);
    expect(find.text('${page1 + page2}'), findsOneWidget);
    expect(find.text('versets'), findsOneWidget);
    expect(wirdStore.today.verses, page1 + page2);
    expect(wirdStore.position(Riwaya.hafs), page1 + page2);

    await t.tap(find.text('Valider'));
    await settle(t);
    expect(find.byType(MushafReaderScreen), findsNothing);
    await close(t);
  });

  testWidgets('la dernière page du Coran termine la khatma', (t) async {
    await open(t, ReaderMode.wird, start: hafs.allVerses.length - 1);
    await t.tap(find.text("J'ai fini"));
    await settle(t);
    expect(wirdStore.khatmas(Riwaya.hafs), 1);
    expect(wirdStore.position(Riwaya.hafs), 0);
    await close(t);
  });

  testWidgets('lecture libre : pas de bouton, rien de compté', (t) async {
    await open(t, ReaderMode.free);
    expect(find.text("J'ai fini"), findsNothing);
    await t.fling(find.byType(PageView), const Offset(500, 0), 1500);
    await settle(t);
    expect(wirdStore.today.verses, 0);
    expect(wirdStore.position(Riwaya.hafs), 0);
    await close(t);
  });
}
