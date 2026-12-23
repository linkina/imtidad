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

  group('khatma ensemble', () {
    final d1 = DateTime(2026, 12, 1);

    test('portions et calendrier', () {
      final g = Group(
        id: 'g',
        name: 'F',
        code: 'ABCDEF',
        ownerUid: 'a',
        riwaya: 'hafs',
        round: 1,
        memberUids: const ['a'],
        pace: Pace.hizb2,
        total: 60,
        startDay: d1,
      );
      expect(g.totalDays, 30);
      expect(g.dayOn(DateTime(2026, 11, 30)), 0);
      expect(g.dayOn(d1), 1);
      expect(g.dayOn(DateTime(2026, 12, 7)), 7);
      expect(g.portion(1), (1, 2));
      expect(g.portion(30), (59, 60));
      expect(g.finishedOn(DateTime(2026, 12, 30)), isFalse);
      expect(g.finishedOn(DateTime(2026, 12, 31)), isTrue);
      // Pages : la dernière portion est plus courte.
      final p = g.copyWith(pace: const Pace(PaceUnit.page, 20), total: 604);
      expect(p.totalDays, 31);
      expect(p.portion(31), (601, 604));
      // Passage à l'heure d'été : toujours un jour par date.
      final s = g.copyWith(startDay: DateTime(2027, 3, 27));
      expect(s.dayOn(DateTime(2027, 3, 29)), 3);
    });

    test('lire, retards, série du cercle, khatma suivante', () async {
      final b = MemoryGroupBackend(uid: 'a');
      var g = await b.create(
        name: 'Famille',
        riwaya: 'hafs',
        memberName: 'Amina',
        pace: Pace.juz,
        total: 30,
        startDay: d1,
      );
      expect(g.round, 1);
      expect(g.legacy, isFalse);
      b.uid = 'b';
      await b.join(g.code, 'Bilal');
      b.uid = 'a';
      g = (await b.group(g.id).first)!;

      Future<List<Member>> members() => b.members(g.id).first;
      Member who(List<Member> ms, String uid) =>
          ms.firstWhere((m) => m.uid == uid);
      final day3 = DateTime(2026, 12, 3);

      // Jour 3 : personne n'a lu, deux jours en retard.
      var ms = await members();
      expect(lateDays(g, who(ms, 'a'), day3), [1, 2]);
      expect(dueDays(g, who(ms, 'a'), day3), [1, 2, 3]);
      expect(pendingFor(g, ms, 'a', day3).single.from, 3);

      for (final d in [1, 2, 3]) {
        await b.setRead(g, who(await members(), 'a'), d, true);
      }
      b.uid = 'b';
      for (final d in [1, 2]) {
        await b.setRead(g, who(await members(), 'b'), d, true);
      }
      b.uid = 'a';
      ms = await members();
      expect(who(ms, 'a').doneCount, 3);
      expect(dueDays(g, who(ms, 'a'), day3), isEmpty);
      expect(pendingFor(g, ms, 'a', day3), isEmpty);
      expect(pendingFor(g, ms, 'b', day3).single.from, 3);
      // Bilal n'a pas encore lu aujourd'hui : la série compte jusqu'à hier.
      expect(circleStreak(g, ms, day3), 2);
      b.uid = 'b';
      await b.setRead(g, who(ms, 'b'), 3, true);
      b.uid = 'a';
      expect(circleStreak(g, await members(), day3), 3);

      // Annuler une coche.
      await b.setRead(g, who(await members(), 'a'), 3, false);
      ms = await members();
      expect(who(ms, 'a').daysIn(1), {1, 2});
      expect(who(ms, 'a').doneCount, 2);

      // Khatma suivante : les jours lus repartent de zéro.
      await b.nextKhatma(g, DateTime(2027, 1, 1));
      final g2 = (await b.group(g.id).first)!;
      expect(g2.round, 2);
      expect(g2.completedKhatmas, 1);
      expect(who(await members(), 'a').daysIn(2), isEmpty);
      // Un second appel avec l'ancien état ne saute pas de khatma.
      await b.nextKhatma(g, DateTime(2027, 1, 1));
      expect((await b.group(g.id).first)!.round, 2);
    });

    test('ancien cercle : converti par la créatrice', () async {
      final old = Group.fromMap('g', {
        'name': 'Famille',
        'code': 'ABCDEF',
        'ownerUid': 'a',
        'split': 'hizb',
        'riwaya': 'hafs',
        'round': 3,
        'memberUids': ['a'],
        'kind': 'free',
      });
      expect(old.legacy, isTrue);
      expect(legacyPace(old), Pace.hizb);
      expect(pendingFor(old, const [], 'a', d1), isEmpty);
      // Khatma du jour en attente (round 0) : khatma 1.
      final waiting = Group.fromMap('h', {'round': 0, 'kind': 'daily'});
      expect(waiting.round, 1);
      expect(legacyPace(waiting), Pace.juz);

      final b = MemoryGroupBackend(uid: 'a')..groups['g'] = old;
      await b.convert(old, legacyPace(old), 60, d1);
      final g = (await b.group('g').first)!;
      expect(g.legacy, isFalse);
      expect((g.round, g.pace, g.total, g.startDay), (3, Pace.hizb, 60, d1));
      // Aller-retour par la base.
      final again = Group.fromMap('g', g.toMap());
      expect(again.legacy, isFalse);
      expect((again.pace, again.startDay), (Pace.hizb, d1));
    });

    test('quitter : la créatrice transmet ; seule, elle supprime', () async {
      final b = MemoryGroupBackend(uid: 'a');
      final g = await b.create(
        name: 'F',
        riwaya: 'hafs',
        memberName: 'A',
        pace: Pace.juz,
        total: 30,
        startDay: d1,
      );
      b.uid = 'b';
      await b.join(g.code, 'B');
      b.uid = 'a';
      await b.leave((await b.group(g.id).first)!);
      expect(b.groups[g.id]!.ownerUid, 'b');
      expect(b.groups[g.id]!.memberUids, ['b']);
      b.uid = 'b';
      await b.leave(b.groups[g.id]!);
      expect(b.groups, isEmpty);
    });

    test('rejoindre : code ressaisi, puis retour après avoir quitté', () async {
      final b = MemoryGroupBackend(uid: 'a');
      final g = await b.create(
        name: 'F',
        riwaya: 'hafs',
        memberName: 'A',
        pace: Pace.juz,
        total: 30,
        startDay: d1,
      );
      b.uid = 'b';
      final joined = await b.join(g.code, 'B');
      final me = b.membersOf[g.id]!['b']!;
      await b.setRead(joined, me, 1, true);
      // Encore membre : le cercle s'ouvre, les jours lus restent.
      expect((await b.join(g.code, 'B')).memberUids, ['a', 'b']);
      expect(b.membersOf[g.id]!['b']!.daysIn(1), {1});
      await b.leave(b.groups[g.id]!);
      expect(b.groups[g.id]!.memberUids, ['a']);
      expect((await b.join(g.code, 'B')).memberUids, ['a', 'b']);
      // Cercle plein : refusé, sauf pour qui en est déjà membre.
      b.groups[g.id] = b.groups[g.id]!.copyWith(
        memberUids: ['b', for (var i = 1; i < maxMembers; i++) 'm$i'],
      );
      expect((await b.join(g.code, 'B')).memberUids, hasLength(maxMembers));
      b.uid = 'c';
      await expectLater(
        b.join(g.code, 'C'),
        throwsA(
          isA<GroupException>().having(
            (e) => e.error,
            'error',
            GroupError.full,
          ),
        ),
      );
    });

    test('PendingItem : ancien format lu', () {
      final p = PendingItem.fromMap({'split': 'juz', 'number': 4})!;
      expect((p.unit, p.from, p.to, p.deadline), (PaceUnit.juz, 4, 4, null));
      final q = PendingItem.fromMap(
        const PendingItem(PaceUnit.page, 3, 9, 1000, 180).toMap(),
      )!;
      expect(
        (q.unit, q.from, q.to, q.deadline, q.remindBefore),
        (PaceUnit.page, 3, 9, 1000, 180),
      );
    });
  });

  group('rappels de groupe', () {
    setUpAll(tzdata.initializeTimeZones);

    test(
      'rappel quotidien tant que la portion du jour n\'est pas lue',
      () async {
        SharedPreferences.setMockInitialValues({});
        final app = await AppSettings.open();
        final prayers = await PrayerSettings.open();
        final db = await newDatabaseFactoryMemory().openDatabase('g.db');
        final now = DateTime(2026, 12, 12, 9);
        final groups = await GroupsStore.open(db);
        final b = MemoryGroupBackend(uid: 'a');
        final g = await b.create(
          name: 'Famille',
          riwaya: 'hafs',
          memberName: 'A',
          pace: Pace.juz,
          total: 30,
          startDay: DateTime(2026, 12, 1),
        );
        final today = DateTime(now.year, now.month, now.day);
        await groups.updatePending(
          g,
          pendingFor(g, await b.members(g.id).first, 'a', today),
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
            recapTitle: 'récap',
          ),
          now: now,
        );

        _wird = await WirdStore.open(db, clock: () => now);
        _hifz = await HifzStore.open(db, clock: () => now);
        _siyam = await SiyamStore.open(db, clock: () => now);
        _adhkar = await AdhkarStore.open(db, clock: () => now);
        await _adhkar.setReminders(morning: false, evening: false);

        final groupReminders = plan().where(
          (r) => r.kind == ReminderKind.groups,
        );
        expect(groupReminders.length, 15); // aujourd'hui 20 h + 14 jours
        expect(groupReminders.first.body, 'reste : Juz 12');

        final me = (await b.members(g.id).first).single;
        await b.setRead(g, me, 12, true);
        await groups.updatePending(
          g,
          pendingFor(g, await b.members(g.id).first, 'a', today),
        );
        expect(groups.pending, isEmpty);
        expect(plan().where((r) => r.kind == ReminderKind.groups), isEmpty);

        // Membre d'un cercle : récap le dimanche à 19 h (13 et 20 déc.).
        await groups.keepPendingFor([g.id]);
        final recaps = plan().where((r) => r.title == 'récap').toList();
        expect([for (final r in recaps) r.time.day], [13, 20]);
        expect(recaps.first.time.hour, 19);

        await groups.keepPendingFor(const []);
        expect(groups.pending, isEmpty);
        expect(plan().where((r) => r.title == 'récap'), isEmpty);
      },
    );
  });
}

late WirdStore _wird;
late HifzStore _hifz;
late SiyamStore _siyam;
late AdhkarStore _adhkar;

String _s(Object? _) => '';
String _parts(String p) => 'reste : $p';
