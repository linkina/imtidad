import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/progress/progress.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';

import 'hifz_store_test.dart' show fakeText;

void main() {
  final text = fakeText();

  test('niveaux selon les jours actifs', () {
    expect(RegularityLevel(0).level, 1);
    expect(RegularityLevel(6).level, 1);
    expect(RegularityLevel(7).level, 2);
    expect(RegularityLevel(7).nextAt, 30);
    expect(RegularityLevel(18).ratio, closeTo(11 / 23, 1e-9));
    expect(RegularityLevel(1095).level, regularityThresholds.length);
    expect(RegularityLevel(2000).isMax, isTrue);
    expect(RegularityLevel(2000).nextAt, isNull);
    expect(RegularityLevel(2000).ratio, 1);
  });

  test('noms des niveaux, de la graine à l\'arbre fruitier', () async {
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(fr.levelName('1'), 'Graine');
    expect(fr.levelName('${regularityThresholds.length}'), 'Arbre fruitier');
    expect(fr.levelTitle(7, fr.levelName('7')), 'Niveau 7 : Fleur');
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    expect(ar.levelName('9'), 'شجرة مثمرة');
  });

  test('un jour actif compte une fois, quelle que soit l\'activité', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('r.db');
    var now = DateTime(2026, 12, 10, 20);
    final wird = await WirdStore.open(db, clock: () => now);
    final hifz = await HifzStore.open(db, clock: () => now);
    final adhkar = await AdhkarStore.open(db, clock: () => now);
    final siyam = await SiyamStore.open(db, clock: () => now);

    // Le 10 : wird et jeûne le même jour.
    await wird.recordRead(Riwaya.hafs, text, [0, 1, 2]);
    await siyam.markFast(DateTime(2026, 12, 10), FastKind.voluntary);
    // Le 11 : quiz de hifz seulement.
    now = DateTime(2026, 12, 11, 9);
    await hifz.recordQuiz(Riwaya.hafs, 5, correct: true);
    // Le 12 : seulement du temps de lecture, sans verset lu : pas actif.
    now = DateTime(2026, 12, 12, 9);
    await wird.addReadingTime(const Duration(minutes: 2));

    final days = activeDays(wird, hifz, adhkar, siyam);
    expect(days, {DateTime(2026, 12, 10), DateTime(2026, 12, 11)});
    expect(RegularityLevel(days.length).level, 1);
  });
}
