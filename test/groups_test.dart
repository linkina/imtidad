import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_store.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';
import 'package:imtidad/src/groups/groups_store.dart';
import 'package:imtidad/src/hifz/hifz_store.dart';
import 'package:imtidad/src/prayer/prayer_settings.dart';
import 'package:imtidad/src/reminders/reminders.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';
import 'package:imtidad/src/wird/wird_store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  test('codes : 6 caractères sans ambiguïté, saisie tolérante', () {
    final r = Random(3);
    for (var i = 0; i < 200; i++) {
      final c = newGroupCode(r);
      expect(c.length, codeLength);
      expect(c, isNot(matches(RegExp('[01OIL]'))));
      expect(normalizeCode(c.toLowerCase()), c);
    }
    expect(normalizeCode(' ab3-d7k '), 'AB3D7K');
    expect(normalizeCode('ab3d7'), isNull); // 5 caractères
  });

  test('normalizeCode', () {
    expect(normalizeCode('abc-def'), 'ABCDEF');
    expect(normalizeCode('ABCDE0'), isNull); // 0 interdit
    expect(normalizeCode('ABCDEFG'), isNull);
  });

  test('cleanName', () {
    expect(cleanName('   '), isNull);
    expect(cleanName('  Sarah   B. '), 'Sarah B.');
    expect(cleanName('x' * 50)!.length, maxNameLength);
  });

  test('khatma : création, parts, fin et khatma suivante', () async {
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'Famille',
      split: KhatmaSplit.juz,
      riwaya: 'hafs',
      memberName: 'Amina',
    );
    expect(g.code.length, 6);
    b.uid = 'b';
    await expectLater(
      b.join('ZZZZZZ', 'Bilal'),
      throwsA(isA<GroupException>()),
    );
    final joined = await b.join(g.code, 'Bilal');
    expect(joined.memberUids, ['a', 'b']);

    await b.claim(joined, 1, 'Bilal');
    b.uid = 'a';
    await expectLater(
      b.claim(joined, 1, 'Amina'),
      throwsA(
        isA<GroupException>().having(
          (e) => e.error,
          'error',
          GroupError.partTaken,
        ),
      ),
    );
    for (var n = 2; n <= 30; n++) {
      await b.claim(joined, n, 'Amina');
    }
    var parts = await b.parts(g.id, 1).first;
    var progress = KhatmaProgress(g.split, parts);
    expect(progress.free, 0);
    expect(progress.firstFree, isNull);
    expect(progress.partsOf('b').map((p) => p.number), [1]);

    for (final p in progress.partsOf('a')) {
      await b.setDone(joined, p, true);
    }
    b.uid = 'b';
    await b.setDone(joined, progress.byNumber[1]!, true);
    parts = await b.parts(g.id, 1).first;
    progress = KhatmaProgress(g.split, parts);
    expect(progress.complete, isTrue);

    final members = await b.members(g.id).first;
    expect(ranking(members).map((m) => (m.name, m.doneCount)), [
      ('Amina', 29),
      ('Bilal', 1),
    ]);

    final current = (await b.group(g.id).first)!;
    await b.nextRound(current);
    final next = (await b.group(g.id).first)!;
    expect(next.round, 2);
    expect(next.completedKhatmas, 1);
    expect(await b.parts(g.id, 2).first, isEmpty);
    // L'historique de la khatma 1 reste.
    expect((await b.parts(g.id, 1).first).length, 30);
  });

  test('quitter libère les parts non lues ; la créatrice transmet', () async {
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'Halaqa',
      split: KhatmaSplit.hizb,
      riwaya: 'warsh',
      memberName: 'A',
    );
    b.uid = 'b';
    await b.join(g.code, 'B');
    final cur = (await b.group(g.id).first)!;
    await b.claim(cur, 5, 'B');
    await b.claim(cur, 6, 'B');
    final p6 = (await b.parts(g.id, 1).first).firstWhere((p) => p.number == 6);
    await b.setDone(cur, p6, true);

    b.uid = 'a';
    await b.leave((await b.group(g.id).first)!);
    expect(await b.group(g.id).first, isNull); // a n'en fait plus partie
    b.uid = 'b';
    final after = (await b.group(g.id).first)!;
    expect(after.ownerUid, 'b');
    expect(after.memberUids, ['b']);

    await b.leave(after);
    // Seule, la dernière personne supprime le cercle.
    expect(b.groups, isEmpty);
  });

  test('la créatrice retire un membre et ses parts non lues', () async {
    final b = MemoryGroupBackend(uid: 'a');
    final g = await b.create(
      name: 'X',
      split: KhatmaSplit.juz,
      riwaya: 'hafs',
      memberName: 'A',
    );
    b.uid = 'c';
    await b.join(g.code, 'C');
    await b.claim((await b.group(g.id).first)!, 3, 'C');
    b.uid = 'a';
    await b.removeMember((await b.group(g.id).first)!, 'c');
    expect((await b.group(g.id).first)!.memberUids, ['a']);
    expect(await b.parts(g.id, 1).first, isEmpty);
  });

  group('cercles répartis', () {
    test('chunks : tranches contiguës, au plus une par unité', () {
      expect(chunks(60, 5), [(1, 12), (13, 24), (25, 36), (37, 48), (49, 60)]);
      expect(chunks(10, 3), [(1, 4), (5, 7), (8, 10)]);
      expect(chunks(3, 5), [(1, 1), (2, 2), (3, 3)]);
      final pages = chunks(604, 7);
      expect(pages.first.$1, 1);
      expect(pages.last.$2, 604);
    });

    test('khatma du jour : attente, démarrage, rotation', () async {
      final b = MemoryGroupBackend(uid: 'a');
      var g = await b.create(
        name: 'Jour',
        split: KhatmaSplit.hizb,
        riwaya: 'hafs',
        memberName: 'A',
        kind: GroupKind.daily,
        target: 3,
      );
      final now = DateTime(2026, 12, 12, 20);
      DateTime fajr(DateTime after) => DateTime(2026, 12, 13, 6, 30);
      expect(g.waiting, isTrue);
      expect(canStartNext(g, const [], now), isFalse);
      b.uid = 'b';
      await b.join(g.code, 'B');
      b.uid = 'c';
      g = await b.join(g.code, 'C');
      expect(canStartNext(g, const [], now), isTrue);

      final (start, deadline) = nextRoundTimes(g, now, fajr);
      await b.startRound(g, start, deadline);
      await b.startRound(g, start, deadline); // doublon ignoré
      g = (await b.group(g.id).first)!;
      expect(g.round, 1);
      expect(g.roundMembers, ['a', 'b', 'c']);
      expect(g.deadline, DateTime(2026, 12, 13, 6, 30).millisecondsSinceEpoch);
      final slots = slotsOf(g);
      expect(
        [for (final s in slots) (s.from, s.to, s.assignee)],
        [(1, 20, 'a'), (21, 40, 'b'), (41, 60, 'c')],
      );

      // C lit sa part ; A et B pas encore.
      await b.completeSlot(g, slots[2], 'C');
      var parts = await b.parts(g.id, 1).first;
      expect(pendingFor(g, parts, 'c', now), isEmpty);
      final pa = pendingFor(g, parts, 'a', now).single;
      expect((pa.unit, pa.from, pa.to), (PartUnit.hizb, 1, 20));
      expect(pa.remindBefore, 180);
      expect(groupProgress(g, parts, now), (1, 3));

      // Avant l'échéance : personne ne peut reprendre.
      expect(slotStates(g, parts, now).where((s) => s.available), isEmpty);

      // Après le Fajr : C lit la part de A à sa place.
      final late = DateTime(2026, 12, 13, 7);
      final states = slotStates(g, parts, late);
      expect(states.where((s) => s.available).map((s) => s.slot.assignee), [
        'a',
        'b',
      ]);
      await b.takeOver(g, slots[0], 'C');
      parts = await b.parts(g.id, 1).first;
      final sa = slotStates(g, parts, late)[0];
      expect(sa.reader, 'c');
      expect(sa.takenOver, isTrue);
      expect(pendingFor(g, parts, 'a', late), isEmpty);
      expect(pendingFor(g, parts, 'c', late).single.from, 1);
      expect(canStartNext(g, parts, late), isFalse);

      await b.setDone(g, parts.firstWhere((p) => p.number == 1), true);
      b.uid = 'b';
      await b.completeSlot(g, slots[1], 'B');
      parts = await b.parts(g.id, 1).first;
      expect(canStartNext(g, parts, late), isTrue);

      // Khatma suivante : les tranches tournent.
      final (s2, d2) = nextRoundTimes(g, late, fajr);
      expect(s2, late);
      await b.startRound(g, s2, d2);
      g = (await b.group(g.id).first)!;
      expect(g.round, 2);
      expect(g.completedKhatmas, 1);
      expect(slotsOf(g).map((s) => s.assignee), ['b', 'c', 'a']);
    });

    test('khatma lue avant l\'échéance : la suivante attend le Fajr', () async {
      final b = MemoryGroupBackend(uid: 'a');
      var g = await b.create(
        name: 'Jour',
        split: KhatmaSplit.hizb,
        riwaya: 'hafs',
        memberName: 'A',
        kind: GroupKind.daily,
        target: 1,
      );
      final now = DateTime(2026, 12, 12, 20);
      DateTime fajr(DateTime after) => DateTime(2026, 12, 13, 6, 30);
      final (st, dl) = nextRoundTimes(g, now, fajr);
      await b.startRound(g, st, dl);
      g = (await b.group(g.id).first)!;
      await b.completeSlot(g, slotsOf(g).single, 'A');
      final parts = await b.parts(g.id, 1).first;
      expect(canStartNext(g, parts, now), isFalse);
      expect(canStartNext(g, parts, DateTime(2026, 12, 13, 6, 31)), isTrue);
    });

    test('entrée libre : pages, délai, membre parti', () async {
      final b = MemoryGroupBackend(uid: 'a');
      var g = await b.create(
        name: 'Libre',
        split: KhatmaSplit.hizb,
        riwaya: 'hafs',
        memberName: 'A',
        kind: GroupKind.open,
        delayDays: 0,
        total: 604,
      );
      b.uid = 'b';
      g = await b.join(g.code, 'B');
      final now = DateTime(2026, 12, 12, 10);
      final (st, dl) = nextRoundTimes(g, now, (d) => d);
      expect(dl, isNull);
      await b.startRound(g, st, dl);
      g = (await b.group(g.id).first)!;
      expect(slotUnit(g), PartUnit.page);
      expect(slotsOf(g).map((s) => (s.from, s.to)), [(1, 302), (303, 604)]);
      // Sans délai, jamais en retard ; mais si B part, sa tranche est libre.
      expect(slotStates(g, const [], now).where((s) => s.available), isEmpty);
      await b.leave(g);
      b.uid = 'a';
      g = (await b.group(g.id).first)!;
      final st2 = slotStates(g, const [], now);
      expect(st2.where((s) => s.available).single.slot.assignee, 'b');
      expect(st2.where((s) => s.available).single.orphan, isTrue);
    });

    test('PendingItem : ancien format lu', () {
      final p = PendingItem.fromMap({'split': 'juz', 'number': 4})!;
      expect((p.unit, p.from, p.to, p.deadline), (PartUnit.juz, 4, 4, null));
      final q = PendingItem.fromMap(
        const PendingItem(PartUnit.page, 3, 9, 1000, 180).toMap(),
      )!;
      expect(
        (q.unit, q.from, q.to, q.deadline, q.remindBefore),
        (PartUnit.page, 3, 9, 1000, 180),
      );
    });
  });

  group('rappels de groupe', () {
    setUpAll(tzdata.initializeTimeZones);

    test('rappel quotidien tant qu\'une part est à lire', () async {
      SharedPreferences.setMockInitialValues({});
      final app = await AppSettings.open();
      final prayers = await PrayerSettings.open();
      final db = await newDatabaseFactoryMemory().openDatabase('g.db');
      final now = DateTime(2026, 12, 12, 9);
      final groups = await GroupsStore.open(db);
      final b = MemoryGroupBackend(uid: 'a');
      final g = await b.create(
        name: 'Famille',
        split: KhatmaSplit.juz,
        riwaya: 'hafs',
        memberName: 'A',
      );
      await b.claim(g, 12, 'A');
      await groups.updatePending(
        g,
        pendingFor(g, await b.parts(g.id, 1).first, 'a', now),
      );
      expect(groups.pending.single.item.from, 12);

      List<PlannedReminder> plan() => planReminders(
        app: app,
        prayers: prayers,
        wird: _wird,
        hifz: _hifz,
        siyam: _siyam,
        adhkar: _adhkar,
        groups: groups,
        partLabel: (p) => 'Juz ${p.item.from}',
        texts: const ReminderTexts(
          fastTitle: _s,
          fastBody: _s,
          hifzTitle: '',
          hifzBody: '',
          wirdTitle: '',
          wirdBody: '',
          streakTitle: '',
          streakBody: '',
          kahfTitle: '',
          kahfBody: '',
          mulkTitle: '',
          mulkBody: '',
          adhkarMorningTitle: '',
          adhkarEveningTitle: '',
          adhkarBody: '',
          groupTitle: 'groupe',
          groupBody: _parts,
        ),
        now: now,
      );

      _wird = await WirdStore.open(db, clock: () => now);
      _hifz = await HifzStore.open(db, clock: () => now);
      _siyam = await SiyamStore.open(db, clock: () => now);
      _adhkar = await AdhkarStore.open(db, clock: () => now);
      await _adhkar.setReminders(morning: false, evening: false);

      final groupReminders = plan().where((r) => r.kind == ReminderKind.groups);
      expect(groupReminders.length, 15); // aujourd'hui 20 h + 14 jours
      expect(groupReminders.first.body, 'reste : Juz 12');

      final part = (await b.parts(g.id, 1).first).single;
      await b.setDone(g, part, true);
      await groups.updatePending(
        g,
        pendingFor(g, await b.parts(g.id, 1).first, 'a', now),
      );
      expect(groups.pending, isEmpty);
      expect(plan().where((r) => r.kind == ReminderKind.groups), isEmpty);

      await groups.keepPendingFor(const []);
      expect(groups.pending, isEmpty);
    });
  });
}

late WirdStore _wird;
late HifzStore _hifz;
late SiyamStore _siyam;
late AdhkarStore _adhkar;

String _s(Object? _) => '';
String _parts(String p) => 'reste : $p';
