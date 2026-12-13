import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/widget/home_widget_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 13, 10);

  WidgetData data() => WidgetData(
    hijri: '4 Rajab 1448',
    prayers: [
      (DateTime(2026, 12, 13, 5, 52), 'Fajr', '05:52'),
      (DateTime(2026, 12, 13, 12, 30), 'Dhuhr', '12:30'),
    ],
    noPrayer: 'Aucune ville',
    wird: 'Lu aujourd\'hui : 1 page',
    wirdPercent: 50,
    streak: 3,
    options: const {'streak': false},
    adhkar: const {
      AdhkarMoment.morning: AdhkarWidgetLine(
        title: 'Adhkar du matin',
        line: '3 / 26 faits',
        fresh: '26 adhkar',
        percent: 11,
      ),
    },
    adhkarSlots: adhkarSlots(now, (d) => DateTime(d.year, d.month, d.day, 15)),
    day: widgetDay(now),
    tasbihLabel: 'Tasbih libre',
    tasbihCount: 12,
    tasbihGoal: 33,
    goalsTitle: 'Objectifs du jour',
    goals: const [
      WidgetGoal(
        id: 'wird',
        label: 'Mon wird du jour',
        auto: true,
        done: true,
        link: 'imtidad://wird',
      ),
      WidgetGoal(id: 'c1', label: 'Sadaqa; | du jour'),
    ],
  );

  test('valeurs lues par les widgets', () {
    final p = data().toPrefs();
    expect(
      p['prayer_list'],
      '${DateTime(2026, 12, 13, 5, 52).millisecondsSinceEpoch}|Fajr|05:52;'
      '${DateTime(2026, 12, 13, 12, 30).millisecondsSinceEpoch}|Dhuhr|12:30',
    );
    expect(p['wird_pct'], '50');
    expect(p['streak'], '3');
    expect(p['opt_hijri'], '1');
    expect(p['opt_streak'], '0');
    expect(p['adhkar_morning_line'], '3 / 26 faits');
    expect(p['adhkar_morning_pct'], '11');
    expect(p['tasbih_count'], '12');
    expect(p['tasbih_goal'], '33');
    expect(p['adhkar_day'], '2026-12-13');
    expect(p['goals_day'], '2026-12-13');
    // Les séparateurs ne passent pas dans les textes.
    expect(
      p['goals'],
      'wird\tMon wird du jour\tauto\t1\timtidad://wird\n'
      'c1\tSadaqa du jour\tmine\t0\t',
    );
    expect(p.containsKey('tasbih_pending'), isFalse);
  });

  test('le jour des objectifs commence à 4 h', () {
    expect(widgetDay(DateTime(2026, 12, 14, 3, 59)), '2026-12-13');
    expect(widgetDay(DateTime(2026, 12, 14, 4)), '2026-12-14');
  });

  test('matin à 4 h, soir à l\'Asr, de la veille au surlendemain', () {
    final slots = adhkarSlots(
      now,
      (d) => DateTime(d.year, d.month, d.day, 15, 5),
    );
    expect(slots, hasLength(8));
    expect(slots.first, (DateTime(2026, 12, 12, 4), AdhkarMoment.morning));
    expect(slots[3], (DateTime(2026, 12, 13, 15, 5), AdhkarMoment.evening));
    expect(slots.last, (DateTime(2026, 12, 15, 15, 5), AdhkarMoment.evening));
  });

  test('mises à jour programmées', () {
    final d = data();
    expect(d.refreshTimes(ImtidadWidget.small, now), [
      DateTime(2026, 12, 13, 12, 30, 1),
    ]);
    expect(
      d.refreshTimes(ImtidadWidget.large, now),
      contains(DateTime(2026, 12, 14)),
    );
    expect(d.refreshTimes(ImtidadWidget.goals, now), [
      DateTime(2026, 12, 14, 4),
      DateTime(2026, 12, 15, 4),
      DateTime(2026, 12, 16, 4),
    ]);
    expect(
      d.refreshTimes(ImtidadWidget.adhkar, now).first,
      DateTime(2026, 12, 13, 15, 0, 1),
    );
    expect(d.refreshTimes(ImtidadWidget.tasbih, now), isEmpty);
  });

  test('objectifs écrits par l\'utilisateur', () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppSettings.open();
    await app.addWidgetGoal('  Sadaqa\t ');
    await app.addWidgetGoal('Prière de Duha');
    await app.addWidgetGoal('   ');
    expect(app.widgetGoals, [('c1', 'Sadaqa'), ('c2', 'Prière de Duha')]);
    await app.removeWidgetGoal('c1');
    await app.addWidgetGoal('Lecture');
    // Un identifiant supprimé ne revient pas.
    expect(app.widgetGoals, [('c2', 'Prière de Duha'), ('c3', 'Lecture')]);
    expect(app.widgetOption('streak'), isTrue);
    await app.setWidgetOption('streak', false);
    expect(app.widgetOption('streak'), isFalse);
  });
}
