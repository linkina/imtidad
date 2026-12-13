import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:imtidad/src/wird/wird_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import 'quran/test_support.dart';

void main() {
  testWidgets('la série s’affiche en flamme avec le nombre de jours', (
    t,
  ) async {
    await t.runAsync(() async {
      final text = loadQuran(hafsDocx);
      final db = await newDatabaseFactoryMemory().openDatabase('b.db');
      var now = DateTime(2026, 12, 10, 10);
      wirdStore = await WirdStore.open(db, clock: () => now);
      await wirdStore.recordRead(Riwaya.hafs, text, [0]);
      now = DateTime(2026, 12, 11, 10);
      await wirdStore.recordRead(Riwaya.hafs, text, [1]);
    });
    expect(wirdStore.streak, 2);

    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: StreakBadge())),
      ),
    );
    await t.pump();
    expect(find.byIcon(Icons.local_fire_department), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('Série : 2 jours'), findsOneWidget);
  });
}
