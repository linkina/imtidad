import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/adhkar/adhkar_data.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';
import 'package:imtidad/src/reminders/reminders.dart';

void main() {
  test('chaque rappel ouvre son propre contenu', () {
    Uri open(ReminderKind k, {AdhkarMoment? m}) =>
        notificationUri(reminderPayload(k, moment: m))!;
    expect(open(ReminderKind.mulk).host, 'sura');
    expect(open(ReminderKind.mulk).queryParameters['n'], '67');
    expect(open(ReminderKind.kahf).queryParameters['n'], '18');
    expect(open(ReminderKind.wird).host, 'wird');
    expect(open(ReminderKind.streak).host, 'wird');
    expect(open(ReminderKind.hifz).host, 'hifz');
    expect(open(ReminderKind.fasting).host, 'siyam');
    expect(open(ReminderKind.groups).host, 'groups');
    final adhkar = open(ReminderKind.adhkar, m: AdhkarMoment.evening);
    expect(adhkar.host, 'adhkar');
    expect(adhkar.queryParameters['m'], 'evening');
    expect(notificationUri(PrayerNotifications.prayerPayload)!.host, 'home');
  });

  test('une notification sans contenu n\'ouvre rien de précis', () {
    expect(notificationUri(null), isNull);
    expect(notificationUri(''), isNull);
    expect(notificationUri('https://exemple.org'), isNull);
  });
}
