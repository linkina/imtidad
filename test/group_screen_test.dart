import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/group_screen.dart';
import 'package:imtidad/src/groups/groups_screen.dart' show openGroup;
import 'package:imtidad/src/groups/groups_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

/// Serveur qui refuse le départ (réseau coupé…).
class _LeaveFails extends MemoryGroupBackend {
  _LeaveFails() : super(uid: 'a');

  @override
  Future<void> leave(Group g) async => throw StateError('hors ligne');
}

void main() {
  setUp(() async {
    final db = await newDatabaseFactoryMemory().openDatabase('gs.db');
    groupsStore = await GroupsStore.open(db);
  });

  testWidgets('khatma ensemble : portion du jour, retards, membres', (t) async {
    final now = DateTime.now();
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'Amina',
      pace: Pace.juz,
      total: 30,
      // Jour 3 aujourd'hui : deux portions en retard.
      startDay: DateTime(now.year, now.month, now.day - 2),
    );
    b.uid = 'b';
    await b.join(g.code, 'Bilal');
    b.uid = 'a';

    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(backend: b, groupId: g.id),
      ),
    );
    await t.pump();
    await t.pump();

    expect(find.text('Portion du jour'), findsOneWidget);
    expect(find.text('Jour 3 sur 30'), findsOneWidget);
    expect(find.text('0 sur 2 ont lu aujourd\'hui'), findsOneWidget);
    expect(find.text('Portions en retard'), findsOneWidget);
    expect(find.textContaining('Pas encore lu'), findsNWidgets(2));
    expect(find.text('Classement'), findsNothing);
    // Créatrice : verset de la semaine et hifz du cercle à choisir, insignes.
    expect(find.text('Choisir le verset de la semaine'), findsOneWidget);
    expect(find.text('Hifz du cercle'), findsOneWidget);
    expect(find.text('Insignes du cercle'), findsOneWidget);
    expect(find.text('1re khatma ensemble'), findsOneWidget);

    await t.tap(find.text('J\'ai lu la portion du jour'));
    await t.pump();
    await t.pump();
    expect(find.text('Lue aujourd\'hui'), findsOneWidget);
    expect(find.text('1 sur 2 ont lu aujourd\'hui'), findsOneWidget);
    expect(groupsStore.pending, isEmpty);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('hifz du cercle : portion du jour et coche', (t) async {
    final now = DateTime.now();
    final b = MemoryGroupBackend(uid: 'a');
    var g = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'Amina',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime(now.year, now.month, now.day),
    );
    b.uid = 'b';
    await b.join(g.code, 'Bilal');
    b.uid = 'a';
    // Jour 2 : versets 6 à 10, le jour 1 est à rattraper.
    await b.setCircleHifz(
      g,
      2,
      from: 1,
      to: 286,
      perDay: 5,
      start: DateTime(now.year, now.month, now.day - 1),
    );

    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(backend: b, groupId: g.id),
      ),
    );
    await t.pump();
    await t.pump();

    expect(find.text('Jour 2 sur 58'), findsOneWidget);
    expect(find.text('Aujourd\'hui : versets 6 à 10'), findsOneWidget);
    expect(find.text('0 sur 2 ont appris la portion du jour'), findsOneWidget);
    expect(find.text('Portions à rattraper'), findsOneWidget);
    expect(find.text('Jour 1 : versets 1 à 5'), findsOneWidget);
    expect(find.text('Avancement de chacun'), findsOneWidget);

    await t.ensureVisible(find.text('Je l\'ai appris'));
    await t.tap(find.text('Je l\'ai appris'));
    await t.pump();
    await t.pump();
    expect(find.text('Appris'), findsOneWidget);
    expect(find.text('1 sur 2 ont appris la portion du jour'), findsOneWidget);
    g = b.groups[g.id]!;
    expect(b.membersOf[g.id]!['a']!.learnedAyat(g), 5);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('quitter échoue : on reste sur le cercle', (t) async {
    final now = DateTime.now();
    final b = _LeaveFails();
    final g = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'Amina',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime(now.year, now.month, now.day),
    );
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openGroup(context, b, g.id),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    await t.tap(find.text('ouvrir'));
    await settle();
    await t.tap(find.byType(PopupMenuButton<String>));
    await settle();
    await t.tap(find.text('Quitter le cercle'));
    await settle();
    await t.tap(find.widgetWithText(FilledButton, 'Quitter le cercle'));
    await settle();
    expect(find.byType(GroupScreen), findsOneWidget);
    expect(
      find.text('L\'opération n\'a pas abouti. Réessaie.'),
      findsOneWidget,
    );

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
