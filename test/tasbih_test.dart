import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  Future<(AdhkarStore, void Function(DateTime))> open() async {
    final db = await newDatabaseFactoryMemory().openDatabase('t.db');
    var now = DateTime(2026, 12, 12, 10);
    final store = await AdhkarStore.open(db, clock: () => now);
    return (store, (DateTime d) => now = d);
  }

  test('objectif atteint, puis un nouveau tour', () async {
    final (store, _) = await open();
    await store.setTasbihGoal(3);
    expect(await store.tasbihTap(), TasbihTap.normal);
    expect(await store.tasbihTap(), TasbihTap.normal);
    expect(await store.tasbihTap(), TasbihTap.goal);
    expect(store.tasbihRounds, 1);
    expect(store.tasbihCount, 3);
    expect(await store.tasbihTap(), TasbihTap.normal);
    expect(store.tasbihCount, 1, reason: 'nouveau tour');
    expect(store.tasbihTotal, 4);
  });

  test('-1 annule le dernier appui, tour compris', () async {
    final (store, _) = await open();
    await store.setTasbihGoal(2);
    await store.tasbihTap();
    await store.tasbihTap();
    expect(store.tasbihRounds, 1);
    await store.tasbihUndo();
    expect(store.tasbihCount, 1);
    expect(store.tasbihRounds, 0);
    expect(store.tasbihTotal, 1);
    expect(store.tasbihOn(store.today), 1);
    await store.tasbihUndo();
    await store.tasbihUndo();
    expect(store.tasbihCount, 0, reason: 'jamais négatif');
    expect(store.tasbihTotal, 0);
  });

  test('sans objectif, pas de tours', () async {
    final (store, _) = await open();
    await store.setTasbihGoal(0);
    for (var i = 0; i < 150; i++) {
      await store.tasbihTap();
    }
    expect(store.tasbihCount, 150);
    expect(store.tasbihRounds, 0);
  });

  test('historique par jour ; la remise à zéro le garde', () async {
    final (store, setNow) = await open();
    await store.tasbihTap();
    await store.tasbihTap();
    // Avant 4 h, c'est encore la veille.
    setNow(DateTime(2026, 12, 13, 2));
    await store.tasbihTap();
    setNow(DateTime(2026, 12, 13, 9));
    await store.tasbihReset();
    await store.tasbihTap();
    expect(store.tasbihOn(DateTime(2026, 12, 12)), 3);
    expect(store.tasbihOn(DateTime(2026, 12, 13)), 1);
    expect(store.tasbihHistory.first.$1, DateTime(2026, 12, 13));
    expect(store.tasbihTotal, 4);
    expect(store.tasbihRounds, 0);
  });

  test('réglages : vibration et confirmation actives par défaut', () async {
    final (store, _) = await open();
    expect(store.tasbihVibrate, isTrue);
    expect(store.tasbihConfirmReset, isTrue);
    await store.setTasbihOptions(vibrate: false, confirmReset: false);
    expect(store.tasbihVibrate, isFalse);
    expect(store.tasbihConfirmReset, isFalse);
  });

  test('rappel tous les 33, seulement si activé', () async {
    final (store, _) = await open();
    await store.setTasbihGoal(100);
    final taps = [for (var i = 0; i < 33; i++) await store.tasbihTap()];
    expect(taps.last, TasbihTap.normal);
    await store.setTasbihOptions(every33: true);
    for (var i = 0; i < 32; i++) {
      await store.tasbihTap();
    }
    expect(await store.tasbihTap(), TasbihTap.mark33);
    expect(store.tasbihCount, 66);
  });

  test('liste personnelle : ajouter, choisir, retirer', () async {
    final (store, _) = await open();
    final mine = await store.addTasbihItem(label: '  mon dhikr ', goal: 7);
    expect(store.tasbihItem?.id, mine.id);
    expect(store.tasbihItem?.label, 'mon dhikr');
    expect(store.tasbihItem?.addedByMe, isTrue);
    expect(store.tasbihGoal, 7);

    final verified = await store.addTasbihItem(dhikrKey: 'me:3', goal: 3);
    expect(store.tasbihItems, hasLength(2));
    expect(verified.addedByMe, isFalse);
    expect(store.tasbihGoal, 3);

    await store.tasbihTap();
    await store.selectTasbihItem(mine);
    expect(store.tasbihCount, 0, reason: 'changer de dhikr repart de zéro');
    expect(store.tasbihGoal, 7);

    await store.removeTasbihItem(mine.id);
    expect(store.tasbihItem, isNull, reason: 'retour au tasbih libre');
    expect(store.tasbihItems.single.dhikrKey, 'me:3');

    await store.selectTasbihItem(null);
    expect(store.tasbihItem, isNull);
  });
}
