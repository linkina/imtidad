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
      await groups.updatePending(g, await b.parts(g.id, 1).first);
      expect(groups.pending.single.number, 12);

      List<PlannedReminder> plan() => planReminders(
        app: app,
        prayers: prayers,
        wird: _wird,
        hifz: _hifz,
        siyam: _siyam,
        adhkar: _adhkar,
        groups: groups,
        partLabel: (p) => 'Juz ${p.number}',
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
      await groups.updatePending(g, await b.parts(g.id, 1).first);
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
