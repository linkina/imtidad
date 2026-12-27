import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sembast/sembast_memory.dart';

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
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/reader/bookmarks.dart';
import 'package:imtidad/src/shell/main_shell.dart';
import 'package:imtidad/src/wird/wird_store.dart';

void main() {
  setUp(() async {
    // Pas de fenêtre d'Al-Kahf quand les tests tournent un vendredi.
    SharedPreferences.setMockInitialValues({'settings.kahfPopup': false});
    appSettings = await AppSettings.open();
    prayerSettings = await PrayerSettings.open();
    final db = await newDatabaseFactoryMemory().openDatabase('o.db');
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

  testWidgets('première ouverture : présentation puis configuration', (
    tester,
  ) async {
    await tester.pumpWidget(const ImtidadApp(locale: Locale('fr')));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenue dans Imtidad'), findsOneWidget);
    expect(find.byType(MainShell), findsNothing);

    // « Passer » pendant la présentation mène à la configuration.
    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    expect(find.text('Choisis ta langue'), findsOneWidget);

    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Choisis ta riwaya'), findsOneWidget);
    await tester.tap(find.text("Warsh 'an Nafi'"));
    await tester.pumpAndSettle();
    expect(appSettings.riwaya, Riwaya.warsh);

    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Ta ville'), findsOneWidget);
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continuer en invité'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer en invité'));
    await tester.pumpAndSettle();
    expect(find.text('Date hégirienne'), findsOneWidget);

    // Sections : toutes cochées ; on retire Siyam.
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Que veux-tu afficher ?'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Siyam'),
      find.text('Que veux-tu afficher ?'),
      const Offset(0, -200),
    );
    await tester.ensureVisible(find.text('Siyam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siyam'));
    await tester.pumpAndSettle();
    expect(appSettings.shows(AppSection.siyam), isFalse);

    // Notifications : tout est éteint, rien pour Siyam.
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Quelles notifications ?'), findsOneWidget);
    expect(prayerSettings.notifies(PrayerName.fajr), isFalse);
    expect(groupsStore.remind, isFalse);
    expect(appSettings.remindEvents, isFalse);
    expect(find.text('Siyam'), findsNothing);

    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('versets').first);
    await tester.pumpAndSettle();
    expect(wirdStore.unit, WirdUnit.verses);

    // Les étapes restantes : affichage, puis « Tout est prêt ».
    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    expect(find.text('Tout est prêt'), findsOneWidget);
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();
    expect(appSettings.onboarded, isTrue);
    expect(find.byType(MainShell), findsOneWidget);
    // Siyam n'a pas d'onglet : il est dans « Plus ».
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Siyam'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Hifz'),
      ),
      findsOneWidget,
    );
    // Le Mushaf a son onglet, juste après l'Accueil.
    expect(appSettings.sections.first, AppSection.quran);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Mushaf'),
      ),
      findsOneWidget,
    );
    // Une annonce du moment (mois sacrés…) peut s'ouvrir : on la ferme.
    while (find.byType(Dialog).evaluate().isNotEmpty) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
    // L'onglet Mushaf demande d'abord si la lecture compte dans le wird.
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Mushaf'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Comment veux-tu lire ?'), findsOneWidget);
    expect(
      find.text('Les pages lues comptent dans ton wird du jour'),
      findsOneWidget,
    );
    expect(
      find.text("Rien n'est compté, ton wird reste où il en est"),
      findsOneWidget,
    );
    // Fermée sans choix : on reste sur l'Accueil.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Comment veux-tu lire ?'), findsNothing);
    expect(find.text('Imtidad'), findsOneWidget);
  });

  test('installation existante : toutes les sections', () {
    expect(appSettings.sections, AppSection.values);
    // Ses notifications ne changent pas.
    expect(appSettings.remindEvents, isTrue);
    expect(prayerSettings.notifies(PrayerName.fajr), isTrue);
  });

  test('sections choisies avant le Coran : il est ajouté une fois', () async {
    SharedPreferences.setMockInitialValues({
      'settings.sections': ['wird', 'adhkar'],
    });
    appSettings = await AppSettings.open();
    expect(appSettings.sections, [
      AppSection.quran,
      AppSection.wird,
      AppSection.adhkar,
    ]);
    // Retiré ensuite dans « Mes sections » : il ne revient pas.
    await appSettings.setSections([AppSection.wird, AppSection.adhkar]);
    expect(appSettings.sections, [AppSection.wird, AppSection.adhkar]);
  });

  testWidgets('arabe : présentation de droite à gauche', (tester) async {
    await tester.pumpWidget(const ImtidadApp(locale: Locale('ar')));
    await tester.pumpAndSettle();
    expect(find.text('مرحبًا بك في امتداد'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('تخطي'))),
      TextDirection.rtl,
    );
  });
}
