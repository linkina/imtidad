import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:imtidad/src/groups/groups_store.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/challenges/dhikr_challenges.dart';
import 'package:imtidad/src/challenges/laylat_qadr.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/ramadan/ramadan_wird.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/app/imtidad_app.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reader/bookmarks.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

Future<void> _start(WidgetTester tester, {Locale? locale}) async {
  await tester.pumpWidget(ImtidadApp(locale: locale));
  await tester.pumpAndSettle();
}

TextDirection _direction(WidgetTester tester) =>
    Directionality.of(tester.element(find.byType(NavigationBar)));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'settings.onboarded': true,
      // Pas de fenêtre d'Al-Kahf quand les tests tournent un vendredi.
      'settings.kahfPopup': false,
    });
    appSettings = await AppSettings.open();
    prayerSettings = await PrayerSettings.open();
    final db = await newDatabaseFactoryMemory().openDatabase('test.db');
    bookmarkStore = await BookmarkStore.open(db);
    wirdStore = await WirdStore.open(db);
    siyamStore = await SiyamStore.open(db);
    hifzStore = await HifzStore.open(db);
    adhkarStore = await AdhkarStore.open(db);
    groupsStore = await GroupsStore.open(db);
    ramadanWird = await RamadanWird.open(db);
    qadrStore = await QadrStore.open(db);
    dhikrChallengeStore = await DhikrChallengeStore.open(db);
  });

  testWidgets('arabe : interface de droite à gauche', (tester) async {
    await _start(tester, locale: const Locale('ar'));
    expect(_direction(tester), TextDirection.rtl);
    expect(find.textContaining('لم تُختر مدينة'), findsOneWidget);
    expect(find.text('الورد'), findsOneWidget);
  });

  testWidgets('français : interface de gauche à droite', (tester) async {
    await _start(tester, locale: const Locale('fr'));
    expect(_direction(tester), TextDirection.ltr);
    expect(find.textContaining('Aucune ville choisie'), findsOneWidget);
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('anglais : interface de gauche à droite', (tester) async {
    await _start(tester, locale: const Locale('en'));
    expect(_direction(tester), TextDirection.ltr);
    expect(find.textContaining('No city chosen'), findsOneWidget);
  });

  testWidgets('la langue choisie dans les réglages est appliquée', (
    tester,
  ) async {
    await appSettings.setLocaleCode('ar');
    await _start(tester);
    expect(_direction(tester), TextDirection.rtl);
    await appSettings.setLocaleCode('fr');
    await tester.pumpAndSettle();
    expect(_direction(tester), TextDirection.ltr);
  });

  testWidgets('les cinq onglets et le choix de riwaya', (tester) async {
    await _start(tester, locale: const Locale('fr'));
    for (final t in ['Accueil', 'Wird', 'Hifz', 'Adhkar', 'Siyam']) {
      expect(find.text(t), findsWidgets);
    }
    await tester.tap(find.text('Warsh'));
    await tester.pumpAndSettle();
    expect(appSettings.riwaya.name, 'warsh');
    await tester.tap(find.text('Siyam').last);
    await tester.pumpAndSettle();
    expect(find.text("J'ai jeûné aujourd'hui"), findsOneWidget);
  });
}
