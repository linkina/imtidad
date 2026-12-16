import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/groups/circle_extras.dart';
import 'package:imtidad/src/groups/group_backend.dart';
import 'package:imtidad/src/groups/group_models.dart';

Member m(String uid, Set<int> days, {int round = 1}) =>
    Member(uid: uid, name: uid, readRound: round, readDays: days);

void main() {
  // Khatma de 30 jours commencée le lundi 7 décembre 2026.
  final g = Group(
    id: 'g',
    name: 'Famille',
    code: 'ABCDEF',
    ownerUid: 'a',
    riwaya: 'hafs',
    round: 1,
    memberUids: const ['a', 'b'],
    startDay: DateTime(2026, 12, 7),
  );

  test('récap de la semaine', () {
    // Mercredi 16 décembre : lundi 14 = jour 8, mercredi = jour 10.
    final today = DateTime(2026, 12, 16);
    final r = weekRecap(
      g,
      [
        m('a', {8, 9, 10}),
        m('b', {8, 10}),
        m('x', {9}),
      ],
      'b',
      today,
    );
    expect(r.days, 3);
    expect(r.allRead, 2); // jours 8 et 10
    expect(r.mine, 2);
    expect(r.portions, 5); // x n'est plus membre
    // Avant le début de la khatma : rien.
    final before = weekRecap(g, [m('a', {})], 'a', DateTime(2026, 12, 1));
    expect(before.days, 0);
  });

  test('semaines complètes', () {
    final all = {for (var d = 1; d <= 14; d++) d};
    // Le 21 décembre (jour 15), deux semaines finies.
    final today = DateTime(2026, 12, 21);
    expect(fullWeeks(g, [m('a', all), m('b', all)], today), 2);
    expect(
      fullWeeks(g, [
        m('a', all),
        m('b', all.difference({9})),
      ], today),
      1,
    );
    // Semaine en cours pas comptée.
    expect(fullWeeks(g, [m('a', all), m('b', all)], DateTime(2026, 12, 20)), 1);
    // Ancienne khatma : jours d'un autre tour ignorés.
    expect(fullWeeks(g, [m('a', all, round: 0), m('b', all)], today), 0);
  });

  test('insignes', () {
    final b = circleBadges(khatmas: 3, weeks: 1, quizzes: 12);
    String earned(BadgeKind k) => [
      for (final x in b)
        if (x.kind == k && x.earned) x.goal,
    ].join(',');
    expect(earned(BadgeKind.khatma), '1,3');
    expect(earned(BadgeKind.week), '1');
    expect(earned(BadgeKind.quiz), '10');
    expect(b.where((x) => !x.earned), hasLength(4));
  });

  test('verset de la semaine affiché 7 jours', () {
    final w = g.copyWith(
      weekSura: 2,
      weekAyah: 255,
      weekDay: DateTime(2026, 12, 14),
    );
    expect(weekVerseShown(g, DateTime(2026, 12, 14)), isFalse);
    expect(weekVerseShown(w, DateTime(2026, 12, 20)), isTrue);
    expect(weekVerseShown(w, DateTime(2026, 12, 21)), isFalse);
    final back = Group.fromMap('g', w.toMap());
    expect(
      (back.weekSura, back.weekAyah, back.weekDay),
      (2, 255, DateTime(2026, 12, 14)),
    );
  });

  test('hifz du cercle : validation gardée en cochant ses jours', () async {
    final b = MemoryGroupBackend(uid: 'a');
    var c = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'A',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime.now(),
    );
    await b.setCircleHifz(c, 67);
    c = b.groups[c.id]!;
    expect(Group.fromMap(c.id, c.toMap()).hifzSura, 67);
    await b.setHifzDone(c, 67);
    var me = b.membersOf[c.id]!['a']!;
    expect(me.hifzDone, {67});
    await b.setRead(c, me, 1, true);
    me = b.membersOf[c.id]!['a']!;
    expect(me.hifzDone, {67});
    expect(Member.fromMap('a', me.toMap()).hifzDone, {67});
  });
}
