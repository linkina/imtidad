import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('ajout dans « Mes adkar » sans changer le tasbih choisi', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('m1.db');
    final store = await AdhkarStore.open(db);
    final chosen = await store.addTasbihItem(label: 'tasbih', goal: 33);
    // Texte saisi par l'utilisateur dans l'app (rien de tapé ici n'est un
    // vrai dhikr).
    final mine = await store.addTasbihItem(
      label: 'texte saisi',
      goal: 3,
      fadl: '  bienfaits saisis  ',
      select: false,
    );
    expect(store.tasbihItem?.id, chosen.id);
    expect(store.myAdhkar.map((i) => i.id), [chosen.id, mine.id]);
    expect(store.myAdhkar.last.fadl, 'bienfaits saisis');
    // Les dhikr de la base ne font pas partie de « Mes adkar ».
    await store.addTasbihItem(dhikrKey: 'me:1', goal: 100, select: false);
    expect(store.myAdhkar, hasLength(2));

    final again = await AdhkarStore.open(db);
    expect(again.myAdhkar.last.fadl, 'bienfaits saisis');
    expect(again.myAdhkar.last.times, 3);
  });

  test(
    'compteur du jour, terminé au nombre de fois, remis à zéro le lendemain',
    () async {
      var now = DateTime(2027, 3, 1, 9);
      final db = await newDatabaseFactoryMemory().openDatabase('m2.db');
      final store = await AdhkarStore.open(db, clock: () => now);
      final a = await store.addTasbihItem(label: 'a', goal: 2, select: false);
      final b = await store.addTasbihItem(label: 'b', goal: 0, select: false);
      expect(b.times, 1);

      expect(await store.myIncrement(a), isFalse);
      expect(await store.myIncrement(a), isTrue);
      expect(await store.myIncrement(a), isFalse);
      expect(store.myCount(a), 2);
      expect(store.myDoneCount(), 1);
      expect(await store.myIncrement(b), isTrue);
      expect(store.myDoneCount(), 2);

      now = DateTime(2027, 3, 2, 9);
      expect(store.myCount(a), 0);
      expect(store.myDoneCount(), 0);
    },
  );

  test('modifier et supprimer', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('m3.db');
    final store = await AdhkarStore.open(db);
    final a = await store.addTasbihItem(label: 'a', goal: 2);
    await store.updateTasbihItem(a.id, label: ' b ', goal: 7, fadl: 'f');
    final edited = store.myAdhkar.single;
    expect(edited.label, 'b');
    expect(edited.times, 7);
    expect(edited.fadl, 'f');
    // Choisi dans le tasbih : l'objectif suit.
    expect(store.tasbihGoal, 7);

    await store.removeTasbihItem(a.id);
    expect(store.myAdhkar, isEmpty);
    expect(store.tasbihItem, isNull);
  });

  test('moment choisi : gardé, et ajouté à la fin de la séance', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('m4.db');
    final store = await AdhkarStore.open(db);
    final free = await store.addTasbihItem(label: 'f', goal: 1, select: false);
    final morning = await store.addTasbihItem(
      label: 'm',
      goal: 3,
      fadl: 'x',
      place: MyDhikrPlace.morning,
      select: false,
    );
    final sleep = await store.addTasbihItem(
      label: 's',
      goal: 1,
      place: MyDhikrPlace.sleep,
      select: false,
    );
    expect(free.place, MyDhikrPlace.free);
    expect(store.myAdhkarAt(MyDhikrPlace.sleep).map((i) => i.id), [sleep.id]);
    expect(store.myAdhkarAt(MyDhikrPlace.waking), isEmpty);

    final again = await AdhkarStore.open(db);
    expect(again.myAdhkar.map((i) => i.place), [
      MyDhikrPlace.free,
      MyDhikrPlace.morning,
      MyDhikrPlace.sleep,
    ]);

    final data = AdhkarData(const [], 'test');
    final m = data.forMoment(AdhkarMoment.morning);
    expect(m, hasLength(1));
    expect(m.single.mine, isTrue);
    expect(m.single.ar, 'm');
    expect(m.single.count, 3);
    expect(data.forMoment(AdhkarMoment.evening), isEmpty);

    // Même compteur dans la séance du matin et dans « Mes adkar ».
    final item = again.myAdhkar[1];
    expect(item.id, morning.id);
    await again.increment(AdhkarMoment.morning, m.single, m);
    expect(again.myCount(item), 1);
    await again.myIncrement(item);
    expect(again.countOf(AdhkarMoment.morning, m.single), 2);
  });

  test('changer de moment', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('m5.db');
    final store = await AdhkarStore.open(db);
    final a = await store.addTasbihItem(label: 'a', goal: 1, select: false);
    await store.updateTasbihItem(
      a.id,
      label: 'a',
      goal: 1,
      place: MyDhikrPlace.evening,
    );
    expect(store.myAdhkar.single.place, MyDhikrPlace.evening);
    expect(store.mineFor(AdhkarMoment.evening), hasLength(1));
    expect(store.mineFor(AdhkarMoment.morning), isEmpty);
  });
}
