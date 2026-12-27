import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/dhikr_challenges.dart';
import 'package:imtidad/src/challenges/month_tasbih.dart';
import 'package:imtidad/src/events/event_announce.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';
import 'package:imtidad/src/quran/quran_repository.dart' show Riwaya;
import 'package:imtidad/src/reminders/reminders.dart';
import 'package:imtidad/src/siyam/siyam_store.dart' show hijriOf;
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'quran/test_support.dart';

/// Lettres de base seulement, pour comparer sans les signes.
String bare(String s) =>
    s.replaceAll('ٱ', 'ا').replaceAll(RegExp(r'[^ء-غف-ي ]'), '');

/// Midi du jour [day] du mois hégirien [month], après [from].
DateTime hijriDay(int month, int day, DateTime from) {
  for (var i = 0; i < 400; i++) {
    final d = DateTime(from.year, from.month, from.day + i, 12);
    final h = hijriOf(d, 0);
    if (h.hMonth == month && h.hDay == day) return d;
  }
  throw StateError('introuvable');
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('compte par formule, gardé jusqu\'à la remise à zéro', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('t.db');
    final store = await DhikrChallengeStore.open(db);
    const p = '1448-7';
    await store.setMonthTasbih(p, 'juwayriya', 3);
    await store.setMonthTasbih(p, 'hawqala', 5);
    expect(store.monthTasbih(p, 'juwayriya'), 3);
    expect(store.monthTasbihTotal(p), 8);
    // Une autre période repart de zéro.
    expect(store.monthTasbih('1448-11', 'juwayriya'), 0);
    final again = await DhikrChallengeStore.open(db);
    expect(again.monthTasbih(p, 'hawqala'), 5);
    await again.setMonthTasbih(p, 'hawqala', 0);
    await again.setMonthTasbih(p, 'juwayriya', -1);
    expect(again.monthTasbihTotal(p), 0);
  });

  test('chaque formule a un texte et une source', () {
    final data = AdhkarData.parse(
      File('assets/adhkar/morning_evening.json').readAsStringSync(),
    );
    expect(sacredFormulas.map((f) => f.id).toSet(), hasLength(10));
    for (final (docx, riwaya) in [
      (hafsDocx, Riwaya.hafs),
      (warshDocx, Riwaya.warsh),
    ]) {
      final mushaf = loadQuran(docx);
      for (final f in sacredFormulas) {
        expect(f.text(data, mushaf, riwaya), isNotEmpty, reason: f.id);
        expect(f.source(data), isNotEmpty, reason: f.id);
      }
      final yunus = sacredFormulas.firstWhere((f) => f.id == 'yunus');
      final words = bare(yunus.text(data, mushaf, riwaya)).split(' ');
      expect(words.first, 'لا');
      expect(words.last, endsWith('لظلمين'));
      expect(words, contains('سبحنك'));
    }
    expect(
      bare(sacredFormulas.first.text(data)),
      startsWith('سبحان الله وبحمده'),
    );
    expect(
      sacredFormulas.firstWhere((f) => f.id == 'salawat').source(data),
      contains('408'),
    );
  });

  test('une notification locale le premier jour des mois sacrés', () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppSettings.open();
    final casa = tz.getLocation('Africa/Casablanca');
    final before = hijriDay(6, 25, DateTime(2027, 1, 1));
    final times = eventReminderTimes(app, casa, before);
    expect(times, hasLength(1));
    final (t, e) = times.single;
    expect(e, AppEvent.sacredMonths);
    expect(t.hour, eventReminderHour);
    expect(hijriOf(t, 0).hMonth, 7);
    expect(monthTasbihOpen(t.subtract(const Duration(days: 1)), 0), isFalse);
    // Événements éteints dans Notifications : aucune notification.
    await app.setReminderPrefs(events: false);
    expect(eventReminderTimes(app, casa, before), isEmpty);
    await app.setReminderPrefs(events: true);
    // Déjà vue cette période : plus de notification.
    await app.markEventsSeen(seenKeysFor(e, t, 0));
    expect(eventReminderTimes(app, casa, before), isEmpty);
    final uri = notificationUri(
      reminderPayload(ReminderKind.event, challenge: e.challenge),
    )!;
    expect(uri.host, 'challenge');
    expect(uri.queryParameters['id'], ChallengeId.sacredTasbih.name);
  });
}
