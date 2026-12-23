import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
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

  test('programme de hifz : portions, retards, versets appris', () async {
    final b = MemoryGroupBackend(uid: 'a');
    var c = await b.create(
      name: 'Famille',
      riwaya: 'hafs',
      memberName: 'A',
      pace: Pace.juz,
      total: 30,
      startDay: DateTime(2026, 12, 7),
    );
    // Al-Baqara (286 versets), 5 par jour à partir du lundi 7 décembre.
    await b.setCircleHifz(
      c,
      2,
      from: 1,
      to: 286,
      perDay: 5,
      start: DateTime(2026, 12, 7),
    );
    c = b.groups[c.id]!;
    expect(c.hasHifzPlan, isTrue);
    expect(c.hifzRound, 1);
    expect(c.hifzTotalDays, 58);
    expect(c.hifzEnd, DateTime(2027, 2, 2));
    expect(c.hifzPortion(1), (1, 5));
    expect(c.hifzPortion(2), (6, 10));
    expect(c.hifzPortion(58), (286, 286));
    final back = Group.fromMap(c.id, c.toMap());
    expect(
      (back.hifzFrom, back.hifzTo, back.hifzPerDay, back.hifzStart),
      (1, 286, 5, DateTime(2026, 12, 7)),
    );

    final today = DateTime(2026, 12, 10); // jour 4
    var me = b.membersOf[c.id]!['a']!;
    expect(hifzLateDays(c, me, today), [1, 2, 3]);
    await b.setHifzDay(c, me, 1, true);
    await b.setHifzDay(c, me, 3, true);
    me = b.membersOf[c.id]!['a']!;
    expect(hifzLateDays(c, me, today), [2]);
    expect(me.learnedAyat(c), 10);
    expect(Member.fromMap('a', me.toMap()).learnedAyat(c), 10);
    // Lire la khatma ne touche pas au hifz.
    await b.setRead(c, me, 1, true);
    me = b.membersOf[c.id]!['a']!;
    expect(me.learnedAyat(c), 10);
    await b.setHifzDay(c, me, 3, false);
    me = b.membersOf[c.id]!['a']!;
    expect(me.learnedAyat(c), 5);

    // Récap : semaine du lundi 7, jours 1 à 4 passés.
    expect(weekRecap(c, [me], 'a', today).ayat, 5);

    // Nouveau programme (depuis le verset 255, 3 par jour) : on repart de
    // zéro.
    await b.setCircleHifz(
      c,
      2,
      from: 255,
      to: 286,
      perDay: 3,
      start: DateTime(2026, 12, 10),
    );
    c = b.groups[c.id]!;
    expect(c.hifzRound, 2);
    expect(c.hifzTotalDays, 11);
    expect(c.hifzPortion(1), (255, 257));
    expect(c.hifzPortion(11), (285, 286));
    expect(me.learnedAyat(c), 0);
    expect(hifzLateDays(c, me, today), isEmpty);

    // Sans rythme : sourate seule (comme avant).
    await b.setCircleHifz(c, 67);
    c = b.groups[c.id]!;
    expect(c.hasHifzPlan, isFalse);
    expect(c.hifzSura, 67);
    expect(Group.fromMap(c.id, c.toMap()).hasHifzPlan, isFalse);
  });

  test('programme de hifz : libellé du début et accord des nombres', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(ar.circleHifzStartDay, isNot(ar.groupsStartDay));
    expect(ar.circleHifzSummary(6, 2, 'X'), '6 آيات في يومين: النهاية يوم X');
    expect(ar.circleHifzSummary(20, 4, 'X'), '20 آية في 4 أيام: النهاية يوم X');
    expect(
      ar.circleHifzSummary(286, 58, 'X'),
      '286 آية في 58 يومًا: النهاية يوم X',
    );
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(fr.circleHifzSummary(3, 1, 'X'), '3 versets en 1 jour : fin le X');
  });
}
