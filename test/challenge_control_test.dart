import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/settings.dart';
import 'package:imtidad/src/challenges/challenge_control.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/events/event_dialog.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';
import 'package:imtidad/src/reminders/reminders.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// Textes de test ordinaires, sans dhikr ni verset.
Map<String, Object?> doc({bool popup = true, bool enabled = true}) => {
  'format': 1,
  'builtin': {
    'kursi': {'enabled': false},
    'kahf': {'from': '2027-02-01', 'to': '2027-02-28'},
    'nimporte': 'pas une map',
  },
  'custom': {
    'essai': {
      'enabled': enabled,
      'from': '2027-03-10',
      'to': '2027-03-20',
      'popup': popup,
      'title': {'ar': 'عنوان', 'fr': 'Titre'},
      'body': {'fr': 'Texte de la fenêtre'},
      'formulas': [
        {'ar': 'كلمة أولى', 'source': 'مصدر'},
        {'ar': '  '},
        'كلمة ثانية',
      ],
    },
    'sansDates': {
      'title': 'عنوان',
      'formulas': ['كلمة'],
    },
    'date fausse': {
      'from': '2027-02-31',
      'to': '2027-03-01',
      'title': 'عنوان',
      'formulas': ['كلمة'],
    },
  },
};

void main() {
  setUpAll(tzdata.initializeTimeZones);
  tearDown(() => challengeControl.apply({'format': 1}));

  test('lecture du document : entrées valides seulement', () {
    expect(ChallengeControl.parse({'format': 2}), isNull);
    final s = ChallengeControl.parse(doc())!;
    expect(s.builtin.keys, unorderedEquals(['kursi', 'kahf']));
    expect(s.custom, hasLength(1));
    final c = s.custom.single;
    expect(c.id, 'essai');
    expect(c.formulas.map((f) => f.ar), ['كلمة أولى', 'كلمة ثانية']);
    expect(c.formulas.first.sourceAr, 'مصدر');
    expect(CustomChallenge.pick(c.title, 'fr'), 'Titre');
    expect(CustomChallenge.pick(c.title, 'en'), 'عنوان');
    expect(CustomChallenge.pick(c.body, 'ar'), 'Texte de la fenêtre');
    // Aller-retour par la copie gardée sur le téléphone.
    final again = ChallengeControl.parse(s.toJson())!;
    expect(again.custom.single.period, c.period);
    expect(again.custom.single.formulas.first.sourceAr, 'مصدر');
  });

  test('désactiver ou dater un défi de l\'app', () {
    challengeControl.apply(doc());
    final feb = DateTime(2027, 2, 10, 12);
    expect(challengeControl.allows('kursi', feb), isFalse);
    expect(challengeControl.allows('kahf', feb), isTrue);
    expect(challengeControl.allows('kahf', DateTime(2027, 3, 1)), isFalse);
    expect(challengeControl.allows('mulk', feb), isTrue);
    expect(challengeOpen(ChallengeId.kursi, feb, 0), isFalse);
    expect(
      currentChallenges(feb, withAdhkar: true).contains(ChallengeId.kursi),
      isFalse,
    );
    challengeControl.apply({'format': 1});
    expect(challengeOpen(ChallengeId.kursi, feb, 0), isTrue);
  });

  test('défi de la console : ouvert entre ses dates incluses', () {
    challengeControl.apply(doc());
    expect(challengeControl.openCustom(DateTime(2027, 3, 9, 23)), isEmpty);
    expect(challengeControl.openCustom(DateTime(2027, 3, 10)), hasLength(1));
    expect(
      challengeControl.openCustom(DateTime(2027, 3, 20, 23)),
      hasLength(1),
    );
    expect(challengeControl.openCustom(DateTime(2027, 3, 21)), isEmpty);
    challengeControl.apply(doc(enabled: false));
    expect(challengeControl.openCustom(DateTime(2027, 3, 12)), isEmpty);
  });

  test('copie gardée sur le téléphone', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = ChallengeControl();
    expect(await a.refresh(prefs, () async => doc()), isTrue);
    expect(await a.refresh(prefs, () async => doc()), isFalse);
    expect(await a.refresh(prefs, () async => null), isFalse);
    final b = ChallengeControl()..loadCache(prefs);
    expect(b.customById('essai')?.formulas, hasLength(2));
  });

  test(
    'une notification le premier jour, puis plus après la fenêtre',
    () async {
      SharedPreferences.setMockInitialValues({});
      final app = await AppSettings.open();
      final casa = tz.getLocation('Africa/Casablanca');
      challengeControl.apply(doc());
      final before = DateTime(2027, 3, 8, 12);
      final times = customReminderTimes(app, casa, before);
      expect(times, hasLength(1));
      final (t, c) = times.single;
      expect(
        (t.year, t.month, t.day, t.hour),
        (2027, 3, 10, eventReminderHour),
      );
      final uri = notificationUri(
        reminderPayload(ReminderKind.event, custom: c.id),
      )!;
      expect(uri.host, 'challenge');
      expect(uri.queryParameters['custom'], 'essai');
      expect(
        customToAnnounce(DateTime(2027, 3, 12), app.seenEvents),
        isNotNull,
      );
      // Événements éteints dans Notifications : aucune notification.
      await app.setReminderPrefs(events: false);
      expect(customReminderTimes(app, casa, before), isEmpty);
      await app.setReminderPrefs(events: true);
      await app.markEventsSeen([customSeenKey(c)]);
      expect(customReminderTimes(app, casa, before), isEmpty);
      expect(customToAnnounce(DateTime(2027, 3, 12), app.seenEvents), isNull);
      // Sans fenêtre : ni notification ni annonce.
      challengeControl.apply(doc(popup: false));
      SharedPreferences.setMockInitialValues({});
      final fresh = await AppSettings.open();
      expect(customReminderTimes(fresh, casa, before), isEmpty);
    },
  );

  testWidgets('la fenêtre d\'un défi de la console', (tester) async {
    final c = ChallengeControl.parse(doc())!.custom.single;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(child: EventDialog(custom: c)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Titre'), findsOneWidget);
    expect(find.text('Texte de la fenêtre'), findsOneWidget);
  });
}
