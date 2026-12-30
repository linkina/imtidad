import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/ramadan/ramadan_wird.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'ancien mode test des événements est retiré : ce qu'il a laissé sur le
/// téléphone d'un testeur doit disparaître à la mise à jour.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un test resté allumé est effacé, le reste est gardé', () async {
    SharedPreferences.setMockInitialValues({
      'settings.testRamadanDay': 2,
      'settings.testRamadanShift': 73,
      'settings.testHijriMonth': 10,
      'settings.seenEvents': ['x-1448'],
      'settings.whiteDaysShown': '2026-12-27',
      'settings.locale': 'ar',
    });
    final settings = await AppSettings.open();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'settings.locale'});
    expect(settings.seenEvents, isEmpty);
    expect(settings.localeCode, 'ar');
  });

  test('sans test allumé, les fenêtres déjà vues le restent', () async {
    SharedPreferences.setMockInitialValues({
      'settings.seenEvents': ['x-1448'],
    });
    expect((await AppSettings.open()).seenEvents, {'x-1448'});
  });

  test('Ramadan à venir, avec une marge de quelques jours', () {
    // Premier jour de Ramadan 1448 d'après le calendrier calculé.
    var start = DateTime(2026, 12, 27);
    while (ramadanPeriod(start, 0) == null) {
      start = DateTime(start.year, start.month, start.day + 1);
    }
    DateTime at(int d) => DateTime(start.year, start.month, start.day + d);
    expect(ramadanPeriod(start, 0)!.hYear, 1448);
    expect(ramadanToCome(1448, DateTime(2026, 12, 27), 0), isTrue);
    expect(ramadanToCome(1447, DateTime(2026, 12, 27), 0), isFalse);
    expect(ramadanToCome(1448, at(-6), 0), isTrue);
    expect(ramadanToCome(1448, at(-2), 0), isFalse);
    expect(ramadanToCome(1448, at(10), 0), isFalse);
    expect(ramadanToCome(1448, at(60), 0), isFalse);
  });

  test('wird de Ramadan commencé pendant un test : effacé', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('old.db');
    final wird = await RamadanWird.open(db);
    final period = RamadanPeriod(
      1448,
      1,
      DateTime(2027, 2, 8),
      DateTime(2027, 3, 9),
    );
    await wird.start(period, 2, Riwaya.warsh);
    await wird.clearIfToCome((_) => false);
    expect(wird.goal, 2);
    await wird.clearIfToCome((y) => y == 1448);
    expect(wird.season, isNull);
    expect((await RamadanWird.open(db)).season, isNull);
  });
}
