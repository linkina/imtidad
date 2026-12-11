import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/quran/kfgqpc_document.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  final data = AdhkarData.parse(
    File('assets/adhkar/morning_evening.json').readAsStringSync(),
  );

  test('base MIT : 34 adhkar, matin et soir', () {
    expect(data.items, hasLength(34));
    final morning = data.forMoment(AdhkarMoment.morning);
    final evening = data.forMoment(AdhkarMoment.evening);
    expect(morning.every((d) => d.type != 2), isTrue);
    expect(evening.every((d) => d.type != 1), isTrue);
    expect(data.items.where((d) => d.quran != null), hasLength(5));
  });

  test('les versets viennent du texte officiel, dans les deux riwayas', () {
    for (final r in Riwaya.values) {
      final text = KfgqpcDocument.parse(File(r.asset).readAsBytesSync());
      final kursi = data.byKey('me:2')!.quran!.paragraphs(text, r);
      final baqara = data.byKey('me:3')!.quran!.paragraphs(text, r);
      final ikhlas = data.byKey('me:4')!.quran!.paragraphs(text, r);
      final s2 = text.suras[1].verses;
      // Ayat al-Kursi suit le verset qui commence par « يَٰٓأَيُّهَا » (Hafs)
      // ou le précède d'un verset coupé en deux (Warsh).
      expect(kursi, hasLength(1));
      expect(baqara.single, endsWith('${s2.last.text}${s2.last.endMarker}'));
      // Toute la sourate : basmala puis les 4 versets.
      expect(ikhlas.first, text.suras[111].headers[1]);
      expect(
        ikhlas.last,
        text.suras[111].verses.map((v) => '${v.text}${v.endMarker}').join(' '),
      );
      // Rien d'inventé : chaque morceau est un verset officiel.
      final kursiVerses = s2.where((v) => kursi.single.contains(v.text));
      expect(kursiVerses, hasLength(r == Riwaya.hafs ? 1 : 2));
    }
  });

  test('séance : compteur, séance terminée, série', () async {
    var now = DateTime(2026, 12, 11, 7);
    final db = await newDatabaseFactoryMemory().openDatabase('a.db');
    final store = await AdhkarStore.open(db, clock: () => now);
    final m = AdhkarMoment.morning;
    final list = data.forMoment(m);
    Future<void> finish(AdhkarMoment m) async {
      for (final d in data.forMoment(m)) {
        while (store.countOf(m, d) < d.count) {
          await store.increment(m, d, data.forMoment(m));
        }
      }
    }

    final first = list.first;
    expect(await store.increment(m, first, list), first.count == 1);
    expect(store.doneCount(m, list), first.count == 1 ? 1 : 0);
    await finish(m);
    expect(store.done(store.today, m), isTrue);
    expect(store.done(store.today, AdhkarMoment.evening), isFalse);
    expect(store.streak, 1);
    expect(store.fullStreak, 0);
    // Le soir, après minuit : compte encore pour le 11.
    now = DateTime(2026, 12, 12, 1);
    await finish(AdhkarMoment.evening);
    expect(store.done(DateTime(2026, 12, 11), AdhkarMoment.evening), isTrue);
    expect(store.fullStreak, 1);
    // Le lendemain matin, l'avancement repart de zéro.
    now = DateTime(2026, 12, 12, 8);
    expect(store.countOf(m, first), 0);
    expect(store.streak, 1);
  });

  test('moment proposé', () {
    expect(momentAt(DateTime(2026, 1, 1, 6)), AdhkarMoment.morning);
    expect(momentAt(DateTime(2026, 1, 1, 16)), AdhkarMoment.evening);
    expect(momentAt(DateTime(2026, 1, 1, 2)), AdhkarMoment.evening);
    expect(
      momentAt(DateTime(2026, 1, 1, 14), asr: DateTime(2026, 1, 1, 13, 50)),
      AdhkarMoment.evening,
    );
  });
}
